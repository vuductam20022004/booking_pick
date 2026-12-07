package com.example.demo.dto.request;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body của POST /api/chu-san/login.
 */
@Getter
@Setter
@NoArgsConstructor
public class ChuSanLoginRequest {

    private String email;
    private String password;
}
