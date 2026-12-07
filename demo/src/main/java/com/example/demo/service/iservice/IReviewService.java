package com.example.demo.service.iservice;

import com.example.demo.dto.request.ReviewRequest;
import com.example.demo.dto.response.ReviewResponse;
import com.example.demo.entity.Review;

import java.util.List;

/**
 * Đánh giá sân.
 */
public interface IReviewService {

    List<ReviewResponse> getReviewsBySanId(Long sanId);

    /**
     * Tạo hoặc cập nhật đánh giá của một người cho một sân.
     *
     * @param userId lấy từ JWT, KHÔNG từ body
     * @throws com.example.demo.exception.BusinessException 403 nếu người này
     *         chưa có đơn thanh toán thành công tại sân đó
     */
    Review createReview(ReviewRequest request, Long userId);
}
