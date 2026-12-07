package com.example.demo.repository;

import com.example.demo.entity.ChuSan;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface ChuSanRepository extends JpaRepository<ChuSan, Long> {

    /**
     * Đăng nhập theo email + mật khẩu thô.
     *
     * @deprecated Không dùng nữa từ khi mật khẩu được hash BCrypt - so sánh
     *         mật khẩu bằng câu WHERE sẽ luôn trượt. Dùng {@link #findByEmail}
     *         rồi đối chiếu qua {@code PasswordEncoder.matches()}
     *         (xem {@code ChuSanServiceImpl#login}). Giữ lại để tham chiếu.
     */
    @Deprecated(since = "refactor")
    Optional<ChuSan> findByEmailAndMatKhau(String email, String matKhau);

    /** Tìm theo email. */
    Optional<ChuSan> findByEmail(String email);

    boolean existsByEmail(String email);

    boolean existsByPhone(String phone);
}
