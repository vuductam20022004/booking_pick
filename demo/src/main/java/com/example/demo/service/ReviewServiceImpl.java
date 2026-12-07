package com.example.demo.service;

import com.example.demo.common.PaymentStatus;
import com.example.demo.dto.request.ReviewRequest;
import com.example.demo.dto.response.ReviewResponse;
import com.example.demo.entity.Review;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.ReviewRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.IReviewService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;

@Service
public class ReviewServiceImpl implements IReviewService {

    private static final Logger log = LoggerFactory.getLogger(ReviewServiceImpl.class);

    private final ReviewRepository reviewRepository;
    private final BookingRepository bookingRepository;
    private final UserRepository userRepository;

    public ReviewServiceImpl(ReviewRepository reviewRepository,
                             BookingRepository bookingRepository,
                             UserRepository userRepository) {
        this.reviewRepository = reviewRepository;
        this.bookingRepository = bookingRepository;
        this.userRepository = userRepository;
    }

    @Override
    public List<ReviewResponse> getReviewsBySanId(Long sanId) {
        return reviewRepository.findBySanId(sanId);
    }

    @Override
    @Transactional
    public Review createReview(ReviewRequest request, Long userId) {
        if (userId == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }

        Long sanId = request.getSan_id();

        if (!bookingRepository.existsBookingWithPaymentStatus(userId, sanId, PaymentStatus.PAID)) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn cần thanh toán thành công một đơn tại sân này để đánh giá");
        }

        // Khóa theo khách để hai lượt gửi đầu tiên không cùng tạo đánh giá.
        userRepository.findByIdForUpdate(userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED));
        List<Review> daCo = reviewRepository.findBySanIdAndUserIdOrderByIdDesc(sanId, userId);
        if (daCo.size() > 1) {
            // Dữ liệu cũ còn trùng (migration 009 chưa chạy): sửa bản mới nhất
            // và báo log, chứ không để request vỡ.
            log.warn("San {} user {} dang co {} danh gia trung - sua ban moi nhat. "
                    + "Chay migration 009 de don.", sanId, userId, daCo.size());
        }

        Review review = daCo.isEmpty() ? new Review() : daCo.get(0);

        // Ghi qua 2 field id, KHÔNG qua quan hệ san/user: 2 quan hệ đó khai báo
        // insertable = false nên setSan()/setUser() như code cũ không ghi được
        // san_id / user_id -> bản ghi lưu xuống bị NULL 2 cột này.
        review.setSanId(sanId);
        review.setUserId(userId);

        review.setRating(request.getSoSao());
        review.setComment(request.getBinhLuan());
        review.setNgayTao(LocalDateTime.now());

        return reviewRepository.save(review);
    }
}
