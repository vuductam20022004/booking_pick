package com.example.demo.repository;

import com.example.demo.dto.response.ReviewResponse;
import com.example.demo.entity.Review;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface ReviewRepository extends JpaRepository<Review, Long> {

    /**
     * Danh sách đánh giá của một sân, map thẳng sang
     * {@link ReviewResponse} bằng constructor expression của JPQL.
     */
    @Query("""
            SELECT new com.example.demo.dto.response.ReviewResponse(
                r.id, u.fullName, u.avtUser, r.comment, r.rating, CAST(r.ngayTao AS string)
            )
            FROM Review r
            JOIN r.user u
            WHERE r.sanId = :sanId
            """)
    List<ReviewResponse> findBySanId(@Param("sanId") Long sanId);

    /**
     * Điểm trung bình và số lượt đánh giá của TẤT CẢ sân, một lần một query.
     *
     * <p>Mỗi dòng: {@code [sanId, diemTrungBinh, soLuot]}.
     *
     * <p>CỐ TÌNH gom một lần cho cả danh sách thay vì hỏi từng sân: danh sách
     * sân là màn hình đầu tiên của app, hỏi theo từng sân là N+1 query.
     *
     * <p>{@code 1.0 * r.rating} là BẮT BUỘC, không phải cho đẹp. Cột
     * {@code soSao} trong DB là {@code int}, nên {@code AVG(soSao)} ở SQL
     * Server trả về int — 5 đánh giá (5,5,4,5,5) ra 4 thay vì 4.8. Nhân 1.0
     * đẩy phép tính sang dấu phẩy động. Lỗi này vô hình khi mọi đánh giá cùng
     * một mức sao, nên rất dễ lọt.
     */
    @Query("SELECT r.sanId, AVG(1.0 * r.rating), COUNT(r) FROM Review r "
            + "WHERE r.sanId IS NOT NULL GROUP BY r.sanId")
    List<Object[]> thongKeDanhGiaTheoSan();

    /**
     * Đánh giá của một người cho một sân, mới nhất trước.
     *
     * <p>Trả về List chứ không Optional là CỐ Ý: dữ liệu cũ có thể còn nhiều
     * đánh giá trùng cho cùng một cặp (migration 009 dọn việc đó). Dùng
     * Optional thì đúng các cặp đang trùng sẽ ném
     * IncorrectResultSizeDataAccessException, tức người dùng cũ không sửa
     * được đánh giá của mình cho tới khi migration chạy.
     */
    List<Review> findBySanIdAndUserIdOrderByIdDesc(Long sanId, Long userId);
}
