package com.example.demo.controller;

import com.example.demo.dto.request.UserRegisterRequest;
import com.example.demo.service.iservice.IUserService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.HashMap;
import java.util.Map;

/**
 * Đăng ký / đăng xuất người dùng (/api/user).
 *
 * <p>Gộp {@code UserRegisterController} và {@code UserLogoutController} cũ.
 * Lưu ý base path là /api/user (số ít), khác với /api/users của
 * {@link UserController} - giữ nguyên để không vỡ client.
 */
@RestController
@RequestMapping("/api/user")
public class UserAccountController {

    private final IUserService userService;

    public UserAccountController(IUserService userService) {
        this.userService = userService;
    }

    /**
     * POST /api/user/register
     *
     * <p>Trả về {@code {"success": true}}. Khi email đã tồn tại,
     * {@code GlobalExceptionHandler} trả 400 với
     * {@code {"status":"error","code":"1001","message":"Email đã được sử dụng!"}}.
     */
    @PostMapping("/register")
    public ResponseEntity<Map<String, Object>> registerUser(@RequestBody UserRegisterRequest request) {
        userService.register(request);

        Map<String, Object> response = new HashMap<>();
        response.put("success", true);
        return ResponseEntity.ok(response);
    }

    /**
     * POST /api/user/logout
     *
     * <p>Token JWT là stateless nên server không cần làm gì; client tự xoá
     * token khỏi storage và điều hướng về màn hình đăng nhập.
     */
    @PostMapping("/logout")
    public ResponseEntity<String> logoutUser() {
        return ResponseEntity.ok("Đăng xuất thành công! Vui lòng xóa token ở client.");
    }
}
