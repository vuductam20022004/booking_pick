package com.example.demo.service;

import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.request.BookingRequest;
import com.example.demo.dto.response.BookingQuoteResponse;
import com.example.demo.entity.BookedAddon;
import com.example.demo.entity.Booking;
import com.example.demo.entity.BookingDetail;
import com.example.demo.entity.BookingIdempotency;
import com.example.demo.event.BookingCreatedEvent;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.BookingIdempotencyRepository;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.IBookingService;
import com.example.demo.service.iservice.IPricingService;
import com.example.demo.utils.StringUtils;
import jakarta.transaction.Transactional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

@Service
public class BookingServiceImpl implements IBookingService {

    private static final Logger log = LoggerFactory.getLogger(BookingServiceImpl.class);

    private final BookingRepository bookingRepository;
    private final BookingIdempotencyRepository idempotencyRepository;
    private final ApplicationEventPublisher eventPublisher;
    private final IPricingService pricingService;
    private final UserRepository userRepository;
    private final BookingSchedule schedule;

    public BookingServiceImpl(BookingRepository bookingRepository,
                              BookingIdempotencyRepository idempotencyRepository,
                              ApplicationEventPublisher eventPublisher,
                              IPricingService pricingService,
                              UserRepository userRepository, BookingSchedule schedule) {
        this.bookingRepository = bookingRepository;
        this.idempotencyRepository = idempotencyRepository;
        this.eventPublisher = eventPublisher;
        this.pricingService = pricingService;
        this.userRepository = userRepository;
        this.schedule = schedule;
    }

    @Override
    @Transactional
    public List<BookedAddon> getBookedServices(Long bookingId, Long userId) {
        Booking booking = bookingRepository.findByIdAndUserId(bookingId, userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND));
        return List.copyOf(booking.getServices());
    }

    @Override
    @Transactional
    public Booking createBooking(BookingRequest request, Long userId, String idempotencyKey) {
        if (userId == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }

        // 1. Đã tạo đơn với khoá này rồi thì trả lại đúng đơn cũ, không tạo mới.
        boolean hasKey = StringUtils.isNotBlank(idempotencyKey);
        if (hasKey) {
            userRepository.findByIdForUpdate(userId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED));
            Booking existing = findByIdempotencyKey(idempotencyKey, userId);
            if (existing != null) {
                log.info("Idempotency-Key {} da tao booking {}, tra lai don cu",
                        idempotencyKey, existing.getId());
                return existing;
            }
        }

        // 2. Giá do SERVER tính, không lấy từ body.
        //
        //    CỐ TÌNH đứng NGOÀI khối try bên dưới: catch ở đó gói mọi exception
        //    thành BOOKING_CREATE_FAILED, nên nếu để lọt vào trong thì lỗi
        //    PRICE_NOT_CONFIGURED (400, "sân chưa có bảng giá") sẽ bị biến thành
        //    1006 kèm message nội bộ.
        BookingQuoteResponse quote = pricingService.quote(
                request.getClubId(), request.getBookingDate(), request.getDetails(), request.getServices());
        if (request.getExpectedTotalPrice() != null && request.getExpectedTotalPrice() != quote.getTotalPrice()) {
            throw new BusinessException(ErrorCode.BOOKING_PRICE_CHANGED);
        }

        // 3. Tạo đơn mới.
        //
        //    Dựng entity NGOÀI khối try: toEntity có thể ném BusinessException riêng
        //    (số tiền tràn int, báo giá lệch số dòng) mà catch bên dưới sẽ gói hết
        //    thành BOOKING_CREATE_FAILED, làm mất mã lỗi đúng. Catch ở đây chỉ để
        //    cho riêng lỗi khi GHI DB.
        schedule.lockCourt(request.getClubId());
        schedule.requireAvailable(request);
        Booking savedBooking = savePricedBooking(request, userId, quote);

        // Khóa dòng khách đã tuần tự hóa các lượt gửi cùng tài khoản.
        if (hasKey) {
            try {
                idempotencyRepository.saveAndFlush(
                        new BookingIdempotency(idempotencyKey, savedBooking.getId(), userId));
            } catch (DataIntegrityViolationException e) {
                throw new BusinessException(ErrorCode.BOOKING_CREATE_FAILED);
            }
        }

        // Việc gửi thông báo do BookingNotificationListener đảm nhiệm.
        eventPublisher.publishEvent(new BookingCreatedEvent(savedBooking));

        return savedBooking;
    }

    Booking savePricedBooking(BookingRequest request, Long userId, BookingQuoteResponse quote) {
        Booking entity = toEntity(request, userId, quote);
        try {
            return bookingRepository.save(entity);
        } catch (DataIntegrityViolationException e) {
            throw new BusinessException(ErrorCode.BOOKING_CREATE_FAILED, ErrorCode.BOOKING_CREATE_FAILED.getMessage(), e);
        }
    }

    // ------------------------------------------------------------- nội bộ

    private Booking findByIdempotencyKey(String idempotencyKey, Long userId) {
        Optional<BookingIdempotency> record = idempotencyRepository.findByIdempotencyKey(idempotencyKey);
        if (record.isEmpty()) {
            return null;
        }

        // Khoá của người khác: coi như không hợp lệ, không được lộ đơn của họ.
        if (!record.get().getUserId().equals(userId)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Idempotency-Key này đã được dùng bởi tài khoản khác");
        }

        return bookingRepository.findById(record.get().getBookingId()).orElse(null);
    }

    /**
     * Dựng entity từ request + báo giá của server.
     *
     * <p>{@code totalHour}, {@code totalPrice} và giá từng slot LẤY TỪ {@code quote},
     * KHÔNG lấy từ body. Trước đây copy thẳng số tiền client gửi lên, nên
     * client sửa một con số trong JSON là đặt được sân giá 0đ — trong khi
     * {@code /api/bookings/quote} đã được khảng định là nguồn sự thật duy nhất
     * về giá nhưng không ai dùng kết quả đó để ghi đơn.
     */
    private Booking toEntity(BookingRequest request, Long userId, BookingQuoteResponse quote) {
        Booking booking = new Booking();
        // userId LẤY TỪ JWT, không phải từ body.
        booking.setUserId(userId);
        booking.setClubId(request.getClubId());
        booking.setBookingDate(request.getBookingDate());
        // Hai dòng này trước là request.getTotalHour() / getTotalPrice().
        booking.setTotalHour(quote.getTotalHour());
        booking.setTotalPrice(toIntTien(quote.getTotalPrice()));
        booking.setPaymentMethod(request.getPaymentMethod());
        if ("MOMO".equalsIgnoreCase(request.getPaymentMethod())) {
            booking.setStatus(Booking.STATUS_PENDING_PAYMENT);
            booking.setExpiresAt(java.time.LocalDateTime.now(BookingSchedule.COURT_ZONE).plusMinutes(15));
        } else {
            booking.setStatus(Booking.STATUS_CONFIRMED);
            booking.setExpiresAt(null);
        }

        List<BookingDetailRequest> detailRequests = request.getDetails();
        List<BookingQuoteResponse.QuoteItem> items = quote.getItems();

        // PricingService sinh đúng một item mỗi detail, theo thứ tự. Đó là hợp
        // đồng ngầm giữa hai lớp, nên kiểm thật thay vì tin rồi zip lệch giá.
        if (items == null || detailRequests == null || items.size() != detailRequests.size()) {
            throw new BusinessException(ErrorCode.INTERNAL_ERROR,
                    "Báo giá trả về số dòng không khớp số khung giờ đã chọn");
        }

        // Dùng list thay đổi được vì Hibernate cần sửa collection này khi
        // quản lý quan hệ one-to-many.
        List<BookingDetail> details = new ArrayList<>(items.size());
        for (int i = 0; i < items.size(); i++) {
            BookingDetailRequest detailRequest = detailRequests.get(i);
            BookingDetail detail = new BookingDetail();
            detail.setFieldId(detailRequest.getFieldId());
            detail.setTimeStart(detailRequest.getTimeStart());
            detail.setTimeEnd(detailRequest.getTimeEnd());
            // Giá slot theo bảng giá, bỏ qua detailRequest.getPrice().
            detail.setPrice(toIntTien(items.get(i).getPrice()));
            detail.setBooking(booking); // liên kết ngược
            details.add(detail);
        }

        booking.setDetails(details);
        booking.getServices().addAll(quote.getServices());
        return booking;
    }

    /**
     * Thu hẹp số tiền {@code long} của báo giá về {@code int} của entity.
     *
     * <p>Dùng {@link Math#toIntExact} để tràn thì ném lỗi, chứ không cast
     * {@code (int)} để số tiền lặng lẽ quấn về âm.
     */
    private static int toIntTien(long tien) {
        try {
            return Math.toIntExact(tien);
        } catch (ArithmeticException e) {
            throw new BusinessException(ErrorCode.PAYMENT_INVALID_AMOUNT,
                    "Số tiền vượt giới hạn cho phép: " + tien, e);
        }
    }
}
