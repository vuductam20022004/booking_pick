package com.example.demo.dto.response;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response của POST /api/chu-san/login.
 *
 * <p>Thay cho {@code HashMap<String, Object>} trong controller cũ.
 * Giữ nguyên đúng 4 key: token, userId, email, fullName.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ChuSanLoginResponse {

    private String token;
    private Long userId;
    private String email;
    private String fullName;
}
