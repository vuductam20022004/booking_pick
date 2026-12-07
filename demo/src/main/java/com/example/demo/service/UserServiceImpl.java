package com.example.demo.service;

import com.example.demo.dto.request.UserRegisterRequest;
import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.exception.ResourceNotFoundException;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.IUserService;
import com.example.demo.utils.NativeQueryUtils;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;

@Service
public class UserServiceImpl implements IUserService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;

    public UserServiceImpl(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    public List<User> getAllUsers() {
        List<Object[]> rows = userRepository.findAllUsers();
        List<User> users = new ArrayList<>(rows.size());
        for (Object[] row : rows) {
            // CHÚ Ý: thứ tự cột ở đây phụ thuộc thứ tự cột THỰC TẾ của bảng users
            // (query là "SELECT * FROM users"). Giữ đúng mapping của code cũ.
            User user = new User();
            user.setId(NativeQueryUtils.asLong(row, 0));
            user.setName(NativeQueryUtils.asString(row, 1));
            user.setPhone(NativeQueryUtils.asString(row, 2));
            user.setDiaChi(NativeQueryUtils.asString(row, 3));
            user.setEmail(NativeQueryUtils.asString(row, 4));
            user.setMatKhau(NativeQueryUtils.asString(row, 5));
            users.add(user);
        }
        return users;
    }

    @Override
    @Transactional
    public User register(UserRegisterRequest request) {
        if (userRepository.existsByEmail(request.getEmail())) {
            throw new BusinessException(ErrorCode.EMAIL_EXISTED);
        }

        User user = new User();
        user.setName(request.getFullName());
        user.setPhone(request.getPhone());
        user.setEmail(request.getEmail());
        // Hash BCrypt, không còn lưu mật khẩu thô vào DB.
        user.setMatKhau(passwordEncoder.encode(request.getMatKhau()));

        return userRepository.save(user);
    }

    @Override
    public User getByEmail(String email) {
        return userRepository.findByEmail(email)
                .orElseThrow(() -> new ResourceNotFoundException(ErrorCode.USER_NOT_FOUND));
    }

    @Override
    @Transactional
    public void updateFcmToken(Long userId, String newToken) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException(
                        ErrorCode.USER_NOT_FOUND, "Không tìm thấy User ID: " + userId));

        user.setFcmToken(newToken);
        userRepository.save(user);
    }
}
