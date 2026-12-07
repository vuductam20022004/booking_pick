package com.example.demo.dto.response;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Kết quả xác thực nội bộ do AuthService trả về.
 */
@Getter
@Setter
@NoArgsConstructor
public class TokenResponse {

    private String token;
    private String message;
    private String status;

    public TokenResponse(String token) {
        this.token = token;
    }

    public TokenResponse(String token, String message) {
        this.token = token;
        this.message = message;
    }
}
