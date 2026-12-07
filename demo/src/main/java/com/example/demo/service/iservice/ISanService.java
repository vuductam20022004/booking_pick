package com.example.demo.service.iservice;

import com.example.demo.entity.San;

import java.util.List;

/**
 * Nghiệp vụ sân bóng.
 */
public interface ISanService {

    /** Toàn bộ sân, thứ tự theo id. */
    List<San> getAllSans();

    /**
     * Toàn bộ sân, kèm khoảng cách và sắp xếp gần trước nếu biết vị trí người dùng.
     *
     * @param lat       vi độ người dùng; null thì trả như {@link #getAllSans()}
     * @param lng       kinh độ người dùng; null thì trả như {@link #getAllSans()}
     * @param banKinhKm chỉ lấy sân trong bán kính này; null = không giới hạn
     */
    List<San> getAllSans(Double lat, Double lng, Double banKinhKm);
}
