package com.example.demo.controller;

import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.IUserService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Thông tin tài khoản đang đăng nhập. Đổi tên từ {@code profileControler}.
 *
 * <p>ĐÃ SỬA: trước đây {@code /api/users/**} là permitAll nên gọi endpoint này
 * mà không gửi token sẽ cho {@code userDetails} = null -> NullPointerException
 * (500). Nay SecurityConfig khai báo {@code /api/users/profile} là
 * {@code .authenticated()} (đặt trước rule permitAll), kèm chốt chặn null dưới
 * đây để chắc chắn trả 401 chứ không bao giờ 500.
 */
@RestController
@RequestMapping("/api/users")
public class ProfileController {

    private final IUserService userService;

    public ProfileController(IUserService userService) {
        this.userService = userService;
    }

    /** GET /api/users/profile */
    @GetMapping("/profile")
    public ResponseEntity<User> getProfile(@AuthenticationPrincipal UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }

        User user = userService.getByEmail(userDetails.getUsername());

        // Chỉ trả về các field public, không lộ matKhau / fcmToken.
        User dto = new User(user.getId(), user.getName(), user.getPhone(),
                user.getEmail(), user.getDiaChi());

        return ResponseEntity.ok(dto);
    }
}
