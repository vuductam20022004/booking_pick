package com.example.demo.controller;

import com.example.demo.common.ApiResponse;
import com.example.demo.dto.request.ReviewRequest;
import com.example.demo.dto.response.ReviewResponse;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.IReviewService;
import com.example.demo.service.iservice.IUserService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Đánh giá sân.
 */
@RestController
@RequestMapping("/api/reviews")
public class ReviewController {

    private final IReviewService reviewService;
    private final IUserService userService;

    public ReviewController(IReviewService reviewService, IUserService userService) {
        this.reviewService = reviewService;
        this.userService = userService;
    }

    /**
     * GET /api/reviews/{sanId} — ĐỌC đánh giá, KHÔNG cần đăng nhập.
     *
     * <p>Cố tình để mở: đánh giá là thông tin công khai, giống như danh sách
     * sân. Chỉ đường GHI mới bị siết.
     */
    @GetMapping("/{sanId}")
    public ResponseEntity<List<ReviewResponse>> getReviewsBySanId(@PathVariable Long sanId) {
        return ResponseEntity.ok(reviewService.getReviewsBySanId(sanId));
    }

    /**
     * POST /api/reviews — đánh giá sân. YÊU CẦU ĐĂNG NHẬP.
     *
     * <p>Danh tính lấy từ JWT, KHÔNG từ body. Gửi lại cho sân đã đánh giá thì
     * SỬA bản cũ chứ không thêm bản mới. Người gửi phải có đơn đã
     * thanh toán thành công tại sân này (403 nếu chưa).
     *
     * <p>KHÔNG trả về entity {@code Review}. Từ khi đánh giá lại là SỬA bản cũ,
     * service trả về entity ĐÃ LOAD TỪ DB — entity đó có 2 quan hệ lazy
     * ({@code user}, {@code san}) là proxy chưa khởi tạo, Jackson serialize
     * proxy sẽ ném "Type definition error: ByteBuddyInterceptor" nên trả 500
     * TRONG KHI đánh giá đã lưu xong. Client nhận 500 rồi gửi lại là rất tệ.
     * Trả envelope gọn như {@code POST /api/chu-san/register} đang làm.
     */
    @PostMapping
    public ResponseEntity<ApiResponse<Void>> createReview(
            @RequestBody @Valid ReviewRequest request,
            @AuthenticationPrincipal UserDetails userDetails) {

        Long userId = requireUserId(userDetails);
        reviewService.createReview(request, userId);
        return ResponseEntity.ok(ApiResponse.success("Đã lưu đánh giá"));
    }

    // ------------------------------------------------------------- nội bộ

    /** Lấy id người dùng từ JWT; ném 401 nếu chưa đăng nhập. */
    private Long requireUserId(UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return userService.getByEmail(userDetails.getUsername()).getId();
    }
}
