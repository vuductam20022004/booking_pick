package com.example.demo.controller;

import com.example.demo.entity.San;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.ISanService;
import org.springframework.web.bind.annotation.CrossOrigin;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Danh sách sân.
 *
 * <p>Giữ {@code @CrossOrigin} như trước refactor; xem
 * {@code com.example.demo.config.WebMvcConfig} nếu muốn chuyển sang CORS toàn cục.
 */
@CrossOrigin(origins = "*")
@RestController
@RequestMapping("/api/sans")
public class SanController {

    private final ISanService sanService;

    public SanController(ISanService sanService) {
        this.sanService = sanService;
    }

    /**
     * GET /api/sans — danh sách sân.
     *
     * <p>Ba tham số dưới đây ĐỀU TUỲ CHỌN. Không truyền gì thì response
     * GIỐNG HỆT như trước, nên bản app đang cài không cần sửa gì:
     * <ul>
     *   <li>{@code lat} + {@code lng}: vị trí người dùng. Có thì mỗi sân kèm thêm
     *       {@code khoangCachKm} và danh sách sắp xếp gần trước;</li>
     *   <li>{@code banKinhKm}: chỉ lấy sân trong bán kính này.</li>
     * </ul>
     *
     * <p>Phải truyền ĐỦ CẢ {@code lat} và {@code lng}: thiếu một trong hai là 400,
     * chứ không âm thầm bỏ qua — client gửi nhầm tên tham số sẽ biết ngay thay
     * vì tưởng tính năng hỏng.
     */
    @GetMapping
    public List<San> getAllSans(
            @RequestParam(value = "lat", required = false) Double lat,
            @RequestParam(value = "lng", required = false) Double lng,
            @RequestParam(value = "banKinhKm", required = false) Double banKinhKm) {

        kiemTraThamSo(lat, lng, banKinhKm);
        return sanService.getAllSans(lat, lng, banKinhKm);
    }

    // ------------------------------------------------------------- nội bộ

    private void kiemTraThamSo(Double lat, Double lng, Double banKinhKm) {
        if ((lat == null) != (lng == null)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Phải truyền đủ cả lat và lng");
        }
        if (lat != null && (!Double.isFinite(lat) || lat < -90 || lat > 90)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "lat phải là số hữu hạn trong khoảng -90 đến 90");
        }
        if (lng != null && (!Double.isFinite(lng) || lng < -180 || lng > 180)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "lng phải là số hữu hạn trong khoảng -180 đến 180");
        }
        if (banKinhKm != null) {
            if (lat == null) {
                throw new BusinessException(ErrorCode.BAD_REQUEST,
                        "banKinhKm chỉ dùng được khi có lat và lng");
            }
            if (!Double.isFinite(banKinhKm) || banKinhKm <= 0) {
                throw new BusinessException(ErrorCode.BAD_REQUEST,
                        "banKinhKm phải là số hữu hạn lớn hơn 0");
            }
        }
    }
}
