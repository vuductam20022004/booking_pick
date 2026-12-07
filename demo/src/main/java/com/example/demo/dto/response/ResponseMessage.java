package com.example.demo.dto.response;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response dạng {status, message}.
 *
 * <p>Giữ lại để tương thích ngược; code mới nên dùng
 * {@code com.example.demo.common.ApiResponse} (cùng 2 key status/message).
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ResponseMessage {

    private String status;
    private String message;
}
