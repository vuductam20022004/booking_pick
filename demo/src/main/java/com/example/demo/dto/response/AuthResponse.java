package com.example.demo.dto.response;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response của POST /api/auth/login trả về cho client.
 */
@Getter
@Setter
@NoArgsConstructor
public class AuthResponse {

    private String token;
    private String message;
    private String status;

    public AuthResponse(String token, String message, String status) {
        this.token = token;
        this.message = message;
        this.status = status;
    }
}
