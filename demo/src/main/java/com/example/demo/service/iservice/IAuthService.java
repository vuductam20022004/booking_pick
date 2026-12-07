package com.example.demo.service.iservice;

import com.example.demo.dto.request.LoginRequest;
import com.example.demo.dto.response.TokenResponse;

/**
 * Xác thực người dùng thường.
 */
public interface IAuthService {

    TokenResponse login(LoginRequest request);
}
