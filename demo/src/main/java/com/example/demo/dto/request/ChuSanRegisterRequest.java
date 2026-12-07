package com.example.demo.dto.request;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body của POST /api/chu-san/register.
 */
@Getter
@Setter
@NoArgsConstructor
public class ChuSanRegisterRequest {

    private String fullName;
    private String phone;
    private String email;
    private String password;
    private String diaChi;
}
