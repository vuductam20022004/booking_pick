package com.example.demo.entity;

import com.fasterxml.jackson.annotation.JsonProperty;
import jakarta.persistence.*;

@Entity
@Table(name = "users")
public class User {
    public User() {
    }


    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "fullName")
    private String fullName;

    @Column(name = "phone")
    private String phone;


    @Column(name = "email")
    private String email;

    /**
     * Mật khẩu đã hash BCrypt.
     *
     * <p>WRITE_ONLY: Jackson KHÔNG serialize field này ra JSON, nên
     * {@code GET /api/users} và {@code GET /api/users/profile} không còn lộ
     * mật khẩu nữa (trước đây trả cả cột này ra ngoài, lúc đó còn là plain text).
     */
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    @Column(name = "matKhau")
    private String matKhau;


    @Column(name = "diaChi")
    private String diaChi;

    @Column(name = "avtUser")
    private String avtUser;

    @Column(name = "fcm_token")
    private String fcmToken;


    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getPhone() {
        return phone;
    }
    public void setPhone(String phone) {
        this.phone = phone;
    }

    public String getName() {
        return fullName;
    }

    public void setName(String fullName) {
        this.fullName = fullName;
    }

    public String getEmail() {
        return email;
    }

    public String getAvtUser() {
        return avtUser;
    }

    public void setEmail(String email) {
        this.email = email;
    }
    public String getMatKhau() {
        return matKhau;
    }
    public void setMatKhau(String matKhau) {
        this.matKhau = matKhau;
    }
    public String getDiaChi() {
        return diaChi;
    }
    public void setDiaChi(String diaChi) {
        this.diaChi = diaChi;
    }

    public void setAvtUser(String avtUser) {
        this.avtUser = avtUser;
    }
    
    public String getFcmToken() {
        return fcmToken;
    }
    public void setFcmToken(String fcmToken) {
        this.fcmToken = fcmToken;
    }

    

    //Hàm khởi tạo cho User
    public User(Long id, String fullName, String phone, String email, String diaChi) {
        this.id = id;
        this.fullName = fullName;
        this.phone = phone;
        this.email = email;
        this.diaChi = diaChi;
    }
}
