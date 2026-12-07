package com.example.demo.service.iservice;

import com.example.demo.dto.request.ChuSanLoginRequest;
import com.example.demo.dto.request.ChuSanRegisterRequest;
import com.example.demo.dto.response.ChuSanLoginResponse;
import com.example.demo.entity.ChuSan;

import java.util.List;

/**
 * Nghiệp vụ tài khoản chủ sân.
 */
public interface IChuSanService {

    ChuSanLoginResponse login(ChuSanLoginRequest request);

    void register(ChuSanRegisterRequest request);

    ChuSan getById(Long id);

    List<ChuSan> getAll();
}
