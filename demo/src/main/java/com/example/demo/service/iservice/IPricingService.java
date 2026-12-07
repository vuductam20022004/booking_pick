package com.example.demo.service.iservice;

import com.example.demo.dto.request.AddonSelection;
import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.response.BookingQuoteResponse;

import java.time.LocalDate;
import java.util.List;

/**
 * Tính giá đặt sân. Tách riêng khỏi IBookingService vì cả luồng đặt sân lẫn
 * AI agent đều cần hỏi giá mà không tạo đơn.
 */
public interface IPricingService {

    /**
     * Báo giá cho danh sách khung giờ.
     *
     * @throws com.example.demo.exception.BusinessException nếu sân không có
     *         bảng giá, hoặc có khung giờ nằm ngoài mọi khung giá đã cấu hình
     */
    BookingQuoteResponse quote(Long clubId, LocalDate bookingDate, List<BookingDetailRequest> details,
                               List<AddonSelection> services);
}
