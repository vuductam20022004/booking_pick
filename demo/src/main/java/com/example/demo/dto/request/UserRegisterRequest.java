package com.example.demo.dto.request;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body của POST /api/user/register.
 */
@Getter
@Setter
@NoArgsConstructor
public class UserRegisterRequest {

    private String fullName;
    private String phone;
    private String email;
    private String matKhau;

    /** Giữ lại để dành: code cũ comment out field này, chưa dùng khi đăng ký. */
    private String diaChi;
}
