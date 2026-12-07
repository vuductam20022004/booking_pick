package com.example.demo.controller;

import com.example.demo.dto.request.FcmTokenRequest;
import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.IUserService;
import com.example.demo.utils.StringUtils;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Thông tin người dùng (/api/users).
 */
@RestController
@RequestMapping("/api/users")
public class UserController {

    private final IUserService userService;

    public UserController(IUserService userService) {
        this.userService = userService;
    }

    /** GET /api/users — chỉ trả về các trường công khai, không lộ mật khẩu/token. */
    @GetMapping
    public List<User> getAllUsers() {
        return userService.getAllUsers().stream()
                .map(user -> new User(
                        user.getId(),
                        user.getName(),
                        user.getPhone(),
                        user.getEmail(),
                        user.getDiaChi()))
                .toList();
    }

    /** PUT /api/users/{id}/fcm-token - chỉ cho phép người dùng tự cập nhật FCM token của mình. */
    @PutMapping("/{id}/fcm-token")
    public ResponseEntity<String> updateFcmToken(@PathVariable Long id,
                                                 @RequestBody FcmTokenRequest request,
                                                 @AuthenticationPrincipal UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        User current = userService.getByEmail(userDetails.getUsername());
        if (!current.getId().equals(id)) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền cập nhật FCM token của tài khoản khác.");
        }
        if (request == null || StringUtils.isBlank(request.getFcmToken())) {
            throw new BusinessException(ErrorCode.FCM_TOKEN_REQUIRED);
        }

        userService.updateFcmToken(current.getId(), request.getFcmToken());
        return ResponseEntity.ok("Cập nhật FCM Token thành công!");
    }
}
