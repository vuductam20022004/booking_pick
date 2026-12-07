package com.example.demo.service;

import com.example.demo.dto.request.AddonSelection;
import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.response.BookingQuoteResponse;
import com.example.demo.entity.BookedAddon;
import com.example.demo.entity.CourtAddon;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.FieldRepository;
import com.example.demo.repository.CourtAddonRepository;
import com.example.demo.service.iservice.IPricingService;
import com.example.demo.utils.NativeQueryUtils;
import com.example.demo.utils.StringUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class PricingServiceImpl implements IPricingService {

    private static final Logger log = LoggerFactory.getLogger(PricingServiceImpl.class);

    /** Mỗi slot dài 30 phút — khớp với lưới chọn giờ của app. */
    private static final int SLOT_MINUTES = 30;

    private static final DateTimeFormatter RANGE_TIME = DateTimeFormatter.ofPattern("HH:mm");

    private final FieldRepository fieldRepository;
    private final CourtAddonRepository addonRepository;

    public PricingServiceImpl(FieldRepository fieldRepository, CourtAddonRepository addonRepository) {
        this.fieldRepository = fieldRepository;
        this.addonRepository = addonRepository;
    }

    @Override
    public BookingQuoteResponse quote(Long clubId, LocalDate bookingDate, List<BookingDetailRequest> details,
                                      List<AddonSelection> services) {
        if (clubId == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Thiếu clubId");
        }
        if (details == null || details.isEmpty()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Chưa chọn khung giờ nào");
        }

        java.util.Set<String> seenSlots = new java.util.HashSet<>();
        for (BookingDetailRequest detail : details) {
            validateSlotShape(detail, seenSlots);
        }

        Map<String, List<PriceBand>> bandsByField = loadPriceBands(clubId);
        if (bandsByField.isEmpty()) {
            throw new BusinessException(ErrorCode.PRICE_NOT_CONFIGURED,
                    "Sân " + clubId + " chưa có bảng giá");
        }

        List<BookingQuoteResponse.QuoteItem> items = new ArrayList<>(details.size());
        long courtTotal = 0;

        for (BookingDetailRequest detail : details) {
            PriceBand band = findBand(bandsByField, detail);
            long price = band.price();
            if (price < 0 || price > Integer.MAX_VALUE - courtTotal) {
                throw new BusinessException(ErrorCode.PAYMENT_INVALID_AMOUNT);
            }
            courtTotal += price;

            items.add(BookingQuoteResponse.QuoteItem.builder()
                    .fieldId(detail.getFieldId())
                    .timeStart(detail.getTimeStart())
                    .timeEnd(detail.getTimeEnd())
                    .price(price)
                    .appliedRange(band.label())
                    .build());
        }

        // Làm tròn giống client cũ: round(số slot * 30 / 60).
        int totalHour = Math.round(details.size() * SLOT_MINUTES / 60f);
        List<BookedAddon> pricedServices = priceServices(clubId, services);
        long serviceTotal = pricedServices.stream().mapToLong(BookedAddon::getLineTotal).sum();
        long totalPrice = courtTotal + serviceTotal;
        if (totalPrice > Integer.MAX_VALUE || totalPrice < 0) {
            throw new BusinessException(ErrorCode.PAYMENT_INVALID_AMOUNT);
        }

        log.debug("Bao gia clubId={} ngay={} slots={} tong={}",
                clubId, bookingDate, details.size(), totalPrice);

        return BookingQuoteResponse.builder()
                .clubId(clubId)
                .bookingDate(bookingDate)
                .totalHour(totalHour)
                .totalPrice(totalPrice)
                .items(items)
                .courtTotal(courtTotal)
                .serviceTotal(serviceTotal)
                .services(pricedServices)
                .build();
    }

    private List<BookedAddon> priceServices(Long clubId, List<AddonSelection> services) {
        if (services == null || services.isEmpty()) {
            return List.of();
        }
        Map<Long, Integer> quantities = new LinkedHashMap<>();
        for (AddonSelection selection : services) {
            if (quantities.putIfAbsent(selection.serviceId(), selection.quantity()) != null) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "Mỗi dịch vụ chỉ được gửi một lần");
            }
        }
        Map<Long, CourtAddon> available = new HashMap<>();
        for (CourtAddon item : addonRepository.findByClubIdAndActiveTrueAndIdIn(clubId, quantities.keySet())) {
            available.put(item.getId(), item);
        }
        if (available.size() != quantities.size()) {
            throw new BusinessException(ErrorCode.BOOKING_SERVICE_UNAVAILABLE);
        }
        List<BookedAddon> priced = new ArrayList<>(services.size());
        quantities.forEach((id, quantity) -> {
            CourtAddon item = available.get(id);
            priced.add(new BookedAddon(id, item.getName(), item.getUnit(), item.getUnitPrice(), quantity));
        });
        return priced;
    }

    // ------------------------------------------------------------- nội bộ

    /**
     * Đọc bảng giá từ DB thay vì hard-code khung giờ như client cũ.
     *
     * <p>Nhờ vậy chủ sân đổi khung giá trong bảng {@code timeSlot} là cả app
     * lẫn agent ăn theo ngay, không phải build lại app.
     */
    private Map<String, List<PriceBand>> loadPriceBands(Long clubId) {
        Map<String, List<PriceBand>> result = new HashMap<>();

        for (Object[] row : fieldRepository.getPriceSanById(clubId)) {
            String fieldName = NativeQueryUtils.asString(row, 0);
            String rangeText = NativeQueryUtils.asString(row, 1);
            BigDecimal price = NativeQueryUtils.asBigDecimal(row, 2);

            if (StringUtils.isBlank(fieldName) || StringUtils.isBlank(rangeText) || price == null) {
                log.warn("Bo qua dong bang gia thieu du lieu: {} | {} | {}", fieldName, rangeText, price);
                continue;
            }

            PriceBand band = parseBand(rangeText, price.longValue());
            if (band != null) {
                result.computeIfAbsent(fieldName, k -> new ArrayList<>()).add(band);
            }
        }
        return result;
    }

    /** "12:00-18:00" -> PriceBand(12:00, 18:00, giá). Null nếu không parse được. */
    private PriceBand parseBand(String rangeText, long price) {
        String[] parts = rangeText.split("-");
        if (parts.length != 2) {
            log.warn("timeRange khong dung dinh dang HH:mm-HH:mm: {}", rangeText);
            return null;
        }
        try {
            LocalTime from = LocalTime.parse(parts[0].trim(), RANGE_TIME);
            LocalTime to = LocalTime.parse(parts[1].trim(), RANGE_TIME);
            return new PriceBand(rangeText.trim(), from, to, price);
        } catch (Exception e) {
            log.warn("Khong doc duoc timeRange {}: {}", rangeText, e.getMessage());
            return null;
        }
    }

    private void validateSlotShape(BookingDetailRequest detail, java.util.Set<String> seenSlots) {
        if (detail == null || StringUtils.isBlank(detail.getFieldId())
                || detail.getTimeStart() == null || detail.getTimeEnd() == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Khung giờ thiếu fieldId, timeStart hoặc timeEnd");
        }
        LocalTime start = detail.getTimeStart();
        LocalTime end = detail.getTimeEnd();
        if (!start.isBefore(end)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Giờ kết thúc phải lớn hơn giờ bắt đầu");
        }
        long minutes = java.time.Duration.between(start, end).toMinutes();
        if (minutes <= 0 || minutes % SLOT_MINUTES != 0) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Mỗi khung giờ đặt sân phải là bội số của 30 phút");
        }
        String slotKey = detail.getFieldId().trim().toLowerCase() + "|" + start + "|" + end;
        if (!seenSlots.add(slotKey)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Không được gửi trùng lặp cùng một khung giờ trong một đơn");
        }
    }

    private PriceBand findBand(Map<String, List<PriceBand>> bandsByField, BookingDetailRequest detail) {
        if (StringUtils.isBlank(detail.getFieldId()) || detail.getTimeStart() == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Khung giờ thiếu fieldId hoặc timeStart");
        }

        List<PriceBand> bands = bandsByField.get(detail.getFieldId());
        if (bands == null) {
            throw new BusinessException(ErrorCode.PRICE_NOT_CONFIGURED,
                    "Sân con " + detail.getFieldId() + " chưa có bảng giá");
        }

        // Khung giá chọn theo giờ BẮT ĐẦU của slot, giống cách client cũ làm.
        LocalTime start = detail.getTimeStart();
        for (PriceBand band : bands) {
            if (band.contains(start)) {
                return band;
            }
        }

        throw new BusinessException(ErrorCode.PRICE_NOT_CONFIGURED,
                "Khung giờ " + start + " của sân " + detail.getFieldId()
                        + " không nằm trong bảng giá nào");
    }

    /** Một khung giá: [from, to) với một mức giá cho mỗi slot 30 phút. */
    private record PriceBand(String label, LocalTime from, LocalTime to, long price) {

        boolean contains(LocalTime time) {
            // Nửa khoảng [from, to): 12:00-18:00 nhận 12:00 nhưng không nhận 18:00,
            // nhờ vậy hai khung liền kề không chồng lên nhau.
            return !time.isBefore(from) && time.isBefore(to);
        }
    }
}
