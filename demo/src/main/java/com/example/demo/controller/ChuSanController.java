package com.example.demo.controller;

import com.example.demo.common.ApiResponse;
import com.example.demo.dto.request.ChuSanLoginRequest;
import com.example.demo.dto.request.ChuSanRegisterRequest;
import com.example.demo.dto.response.ChuSanLoginResponse;
import com.example.demo.entity.ChuSan;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.security.OwnerPrincipal;
import com.example.demo.service.iservice.IChuSanService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Tài khoản chủ sân.
 *
 * <p>Trước refactor controller này gọi thẳng {@code ChuSanRepository};
 * nay đi qua {@link IChuSanService}.
 */
@RestController
@RequestMapping("/api/chu-san")
public class ChuSanController {

    private final IChuSanService chuSanService;

    public ChuSanController(IChuSanService chuSanService) {
        this.chuSanService = chuSanService;
    }

    /** POST /api/chu-san/login */
    @PostMapping("/login")
    public ResponseEntity<ChuSanLoginResponse> login(@RequestBody ChuSanLoginRequest request) {
        return ResponseEntity.ok(chuSanService.login(request));
    }

    /** POST /api/chu-san/register */
    @PostMapping("/register")
    public ResponseEntity<ApiResponse<Void>> register(@RequestBody ChuSanRegisterRequest request) {
        chuSanService.register(request);
        return ResponseEntity.ok(ApiResponse.success("Tạo tài khoản thành công"));
    }

    /** GET /api/chu-san/me/{id} */
    @GetMapping("/me/{id}")
    public ResponseEntity<ChuSan> getChuSanById(@PathVariable Long id,
                                                @AuthenticationPrincipal OwnerPrincipal owner) {
        if (owner == null || owner.id() == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        if (!owner.id().equals(id)) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền xem thông tin chủ sân khác.");
        }
        return ResponseEntity.ok(chuSanService.getById(id));
    }

    /** GET /api/chu-san/all */
    @GetMapping("/all")
    public ResponseEntity<List<ChuSan>> getAllChuSan() {
        return ResponseEntity.ok(chuSanService.getAll());
    }
}
