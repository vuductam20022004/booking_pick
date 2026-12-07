package com.example.demo.dto.response;

import com.example.demo.entity.Booking;
import com.example.demo.entity.User;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Ghép booking + người đặt. Đổi tên từ {@code BookingWithUserDTO}
 * (hậu tố DTO là thừa khi đã nằm trong package dto).
 * Chưa có endpoint dùng - giữ lại cho màn hình chủ sân xem đơn.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class BookingWithUserResponse {

    private Booking booking;
    private User user;
}
