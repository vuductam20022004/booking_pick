package com.example.demo.dto.response;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Doanh thu theo tháng. Đổi tên từ {@code MonthlyRevenueDTO}.
 * Chưa có endpoint dùng - giữ lại cho màn hình thống kê của chủ sân.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class MonthlyRevenueResponse {

    private int month;
    private int year;
    private long revenue;
}
