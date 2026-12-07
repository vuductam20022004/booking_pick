package com.example.demo.dto.response;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Token trả về cho chủ sân. Chưa có endpoint dùng - giữ lại để dành.
 */
@Getter
@Setter
@NoArgsConstructor
public class ChuSanTokenResponse {

    private String token;
    private String message;

    public ChuSanTokenResponse(String token) {
        this.token = token;
        this.message = "OK";
    }

    public ChuSanTokenResponse(String token, String message) {
        this.token = token;
        this.message = message;
    }
}
