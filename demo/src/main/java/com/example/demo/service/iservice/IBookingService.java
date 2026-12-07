package com.example.demo.service.iservice;

import com.example.demo.dto.request.BookingRequest;
import com.example.demo.entity.BookedAddon;
import com.example.demo.entity.Booking;

import java.util.List;

/**
 * Nghiệp vụ đặt sân.
 */
public interface IBookingService {

    /**
     * Tạo đơn đặt sân.
     *
     * @param request        thông tin đơn (KHÔNG chứa userId — xem BookingRequest)
     * @param userId         lấy từ JWT ở tầng controller, không bao giờ từ body
     * @param idempotencyKey khoá chống tạo trùng đơn; null nếu client không gửi
     */
    Booking createBooking(BookingRequest request, Long userId, String idempotencyKey);

    List<BookedAddon> getBookedServices(Long bookingId, Long userId);
}
