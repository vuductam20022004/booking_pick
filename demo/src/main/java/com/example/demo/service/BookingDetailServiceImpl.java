package com.example.demo.service;

import com.example.demo.common.PaymentStatus;
import com.example.demo.dto.response.BookingDetailResponse;
import com.example.demo.repository.BookingDetailRepository;
import com.example.demo.service.iservice.IBookingDetailService;
import com.example.demo.utils.NativeQueryUtils;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Map;

@Service
public class BookingDetailServiceImpl implements IBookingDetailService {

    private final BookingDetailRepository bookingDetailRepository;

    public BookingDetailServiceImpl(BookingDetailRepository bookingDetailRepository) {
        this.bookingDetailRepository = bookingDetailRepository;
    }

    @Override
    public List<BookingDetailResponse> getBookingByUser(Long userId) {
        return bookingDetailRepository.findBookingDetailsByUserId(userId, PaymentStatus.PAID.name()).stream()
                .map(BookingDetailServiceImpl::toResponse)
                .toList();
    }

    @Override
    public List<Map<String, Object>> getReservedSlotsByClub(Long clubId) {
        return bookingDetailRepository.findReservedSlotsByClub(
                clubId, java.time.LocalDateTime.now(BookingSchedule.COURT_ZONE));
    }

    /**
     * Map một dòng native query sang DTO.
     * Dùng {@link NativeQueryUtils} nên cột NULL trả về null thay vì
     * NullPointerException như code cũ.
     */
    private static BookingDetailResponse toResponse(Object[] row) {
        return new BookingDetailResponse(
                NativeQueryUtils.asString(row, 0),   // booking_date
                NativeQueryUtils.asString(row, 1),   // field_id
                NativeQueryUtils.asString(row, 2),   // time_start
                NativeQueryUtils.asString(row, 3),   // time_end
                NativeQueryUtils.asLong(row, 4),     // ma_dat_lich
                NativeQueryUtils.asString(row, 5),   // nameSan
                NativeQueryUtils.asString(row, 6),   // diaChi
                NativeQueryUtils.asLong(row, 7),     // id_san
                NativeQueryUtils.asString(row, 8),   // name_chu_san
                NativeQueryUtils.asString(row, 9),   // phone_chu_san
                NativeQueryUtils.asLong(row, 10),    // chu_san_id
                NativeQueryUtils.asString(row, 11),  // name_nguoi_dat
                NativeQueryUtils.asString(row, 12),  // phone_nguoi_dat
                NativeQueryUtils.asLong(row, 13),    // id_nguoi_dung
                NativeQueryUtils.asLong(row, 14),    // trang_thai_check_in
                Long.valueOf(1).equals(NativeQueryUtils.asLong(row, 15)), // can_review
                NativeQueryUtils.asLong(row, 16));    // booking_id
    }
}
