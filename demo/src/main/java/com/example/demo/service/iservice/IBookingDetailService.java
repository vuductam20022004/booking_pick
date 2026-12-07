package com.example.demo.service.iservice;

import com.example.demo.dto.response.BookingDetailResponse;

import java.util.List;
import java.util.Map;

/**
 * Truy vấn chi tiết đặt sân (lịch sử của user, slot đã bị chiếm của sân).
 */
public interface IBookingDetailService {

    /** Lịch sử đặt sân của một người dùng. */
    List<BookingDetailResponse> getBookingByUser(Long userId);

    /** Các khung giờ đã có người đặt của một sân. */
    List<Map<String, Object>> getReservedSlotsByClub(Long clubId);
}
