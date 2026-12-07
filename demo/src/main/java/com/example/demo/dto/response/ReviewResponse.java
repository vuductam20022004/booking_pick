package com.example.demo.dto.response;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Một đánh giá trả về cho client (GET /api/reviews/{sanId}).
 *
 * <p>CHÚ Ý: constructor 6 tham số được JPQL trong
 * {@code ReviewRepository#findBySanId} gọi qua {@code new ...ReviewResponse(...)}.
 * Đổi thứ tự / kiểu field sẽ làm vỡ câu query đó.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ReviewResponse {

    private Long id;
    private String fullName;
    private String avtUser;
    private String comment;
    private double rating;
    private String createdAt;
}
