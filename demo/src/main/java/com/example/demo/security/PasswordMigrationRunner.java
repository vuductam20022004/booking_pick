package com.example.demo.security;

import com.example.demo.entity.ChuSan;
import com.example.demo.entity.User;
import com.example.demo.repository.ChuSanRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.utils.StringUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * Hash lại một lần toàn bộ mật khẩu còn lưu plain text trong bảng
 * {@code users} và {@code chuSan}.
 *
 * <p>MẶC ĐỊNH KHÔNG CHẠY. Để chạy:
 * <ol>
 *   <li>BACKUP DATABASE (việc này ghi đè cột matKhau, không hoàn tác được);</li>
 *   <li>đặt {@code app.security.migrate-plain-passwords=true} trong
 *       application.properties;</li>
 *   <li>khởi động app một lần, đọc log xem đã hash bao nhiêu bản ghi;</li>
 *   <li>đổi property về {@code false} (hoặc xoá) để lần sau không chạy nữa.</li>
 * </ol>
 *
 * <p>Bản ghi đã là hash BCrypt sẽ được bỏ qua, nên chạy lại nhiều lần cũng
 * không hash hai lần.
 */
@Component
@ConditionalOnProperty(name = "app.security.migrate-plain-passwords", havingValue = "true")
public class PasswordMigrationRunner implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(PasswordMigrationRunner.class);

    private final UserRepository userRepository;
    private final ChuSanRepository chuSanRepository;
    private final PasswordEncoder passwordEncoder;

    public PasswordMigrationRunner(UserRepository userRepository,
                                   ChuSanRepository chuSanRepository,
                                   PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.chuSanRepository = chuSanRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        log.warn("=== BAT DAU hash lai mat khau plain text ===");
        log.info("Da hash {} ban ghi trong bang users", migrateUsers());
        log.info("Da hash {} ban ghi trong bang chuSan", migrateChuSan());
        log.warn("=== XONG. Hay dat app.security.migrate-plain-passwords=false ===");
    }

    private int migrateUsers() {
        List<User> users = userRepository.findAll();
        int count = 0;
        for (User user : users) {
            if (needsHashing(user.getMatKhau())) {
                user.setMatKhau(passwordEncoder.encode(user.getMatKhau()));
                userRepository.save(user);
                count++;
            }
        }
        return count;
    }

    private int migrateChuSan() {
        List<ChuSan> owners = chuSanRepository.findAll();
        int count = 0;
        for (ChuSan owner : owners) {
            if (needsHashing(owner.getMatKhau())) {
                owner.setMatKhau(passwordEncoder.encode(owner.getMatKhau()));
                chuSanRepository.save(owner);
                count++;
            }
        }
        return count;
    }

    private boolean needsHashing(String storedPassword) {
        return StringUtils.isNotBlank(storedPassword) && !isBcryptHash(storedPassword);
    }

    /** Hash BCrypt luôn dài 60 ký tự và bắt đầu bằng $2a$ / $2b$ / $2y$. */
    private static boolean isBcryptHash(String value) {
        return value != null
                && value.length() == 60
                && (value.startsWith("$2a$") || value.startsWith("$2b$") || value.startsWith("$2y$"));
    }
}
