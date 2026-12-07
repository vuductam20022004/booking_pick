package com.example.demo.service.iservice;

import com.example.demo.dto.request.UserRegisterRequest;
import com.example.demo.entity.User;

import java.util.List;

/**
 * Nghiệp vụ người dùng thường.
 */
public interface IUserService {

    List<User> getAllUsers();

    /** Đăng ký tài khoản mới, ném BusinessException nếu email đã tồn tại. */
    User register(UserRegisterRequest request);

    /** Lấy user theo email, ném ResourceNotFoundException nếu không có. */
    User getByEmail(String email);

    void updateFcmToken(Long userId, String newToken);
}
