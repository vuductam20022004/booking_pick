package com.example.demo.dto.request;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;

/**
 * Body cập nhật giá một khung giờ.
 * Chưa có endpoint dùng - giữ lại cho chức năng chủ sân sửa giá sân.
 */
@Getter
@Setter
@NoArgsConstructor
public class PriceUpdateRequest {

    private Long timeSlotId;
    private BigDecimal newPrice;
}
