package com.example.demo.security;

import com.example.demo.repository.ChuSanRepository;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.HttpStatusEntryPoint;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

/**
 * Cấu hình Spring Security.
 *
 * <p>Hai endpoint đã được siết so với trước refactor: POST /api/bookings và
 * GET /api/bookings/booked-user. Xem ghi chú CẦN XEM LẠI còn lại bên dưới.
 */
@Configuration
public class SecurityConfig {

    /**
     * ĐÃ SỬA: thay {@code NoOpPasswordEncoder} (mật khẩu lưu plain text) bằng
     * BCrypt thuần.
     *
     * <p>Toàn bộ mật khẩu cũ trong DB đã được {@link PasswordMigrationRunner}
     * hash lại, nên không còn cần encoder chuyển tiếp nữa: từ giờ mật khẩu
     * plain text trong DB sẽ KHÔNG đăng nhập được.
     */
    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public AuthenticationManager authenticationManager(AuthenticationConfiguration configuration) throws Exception {
        return configuration.getAuthenticationManager();
    }

    @Bean
    public JwtAuthenticationFilter jwtAuthenticationFilter(JwtTokenProvider jwtTokenProvider,
                                                           UserDetailsService userDetailsService,
                                                           ChuSanRepository chuSanRepository) {
        return new JwtAuthenticationFilter(jwtTokenProvider, userDetailsService, chuSanRepository);
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http,
                                           JwtAuthenticationFilter jwtAuthenticationFilter) throws Exception {
        http
                .csrf(csrf -> csrf.disable())
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/api/auth/**").permitAll()
                        .requestMatchers("/api/sans/**").permitAll()
                        .requestMatchers("/api/fields/**").permitAll()
                        // POST /api/bookings CỐ TÌNH không còn permitAll:
                        // tạo đơn là hành động tiêu tiền, bắt buộc phải biết
                        // người đặt là ai. userId lấy từ JWT chứ không từ body.
                        .requestMatchers("/api/bookings/booked-fields/**").permitAll()
                        // GET /api/bookings/booked-user CỐ TÌNH không còn permitAll:
                        // lịch sử đặt sân là dữ liệu riêng. Route cũ có /{userId} đã
                        // bỏ hẳn — đổi số trong URL từng đọc được lịch sử người khác.
                        // userId giờ lấy từ JWT (xem BookingController).
                        .requestMatchers("/api/user/register").permitAll()
                        .requestMatchers("/api/user/logout").permitAll()
                        // ĐỌC đánh giá mở (thông tin công khai), GHI thì bắt
                        // đăng nhập: trước đây POST /api/reviews permitAll và nhận
                        // user_id từ body, nên ai cũng tự bơm sao cho sân bất kỳ,
                        // đứng tên người khác, không giới hạn số lần.
                        // Matcher cụ thể phải đứng TRƯỚC matcher chung.
                        .requestMatchers(HttpMethod.POST, "/api/reviews").authenticated()
                        .requestMatchers(HttpMethod.GET, "/api/reviews/**").permitAll()

                        // Người dùng & FCM đều yêu cầu JWT; danh tính kiểm từ token.
                        .requestMatchers("/api/users/**").authenticated()
                        .requestMatchers("/api/notifications/**").authenticated()

                        // Đăng nhập / đăng ký chủ sân phải mở, nếu không thì muốn lấy
                        // token lại phải có token sẵn.
                        .requestMatchers("/api/chu-san/login", "/api/chu-san/register").permitAll()

                        // Toàn bộ API Cổng Chủ sân & FCM chủ sân yêu cầu JWT có ROLE_OWNER (tách biệt với khách hàng).
                        .requestMatchers("/api/owner/**", "/api/chu-san/**", "/api/fcm/**").hasRole("OWNER")

                        // Real-time SSE và trạng thái đang chọn / tạm khóa slot mở công khai tương tự /booked-fields,
                        // còn SSE chat 1-1 và chat nhóm rơi xuống anyRequest().authenticated().
                        .requestMatchers(HttpMethod.GET, "/api/realtime/clubs/*/schedule").permitAll()
                        .requestMatchers("/api/realtime/clubs/*/holds/**").permitAll()

                        // IPN của MoMo: server MoMo gọi vào, không có JWT của
                        // mình nên buộc phải mở. Tính xác thực dựa hoàn toàn
                        // vào chữ ký HMAC trong body (xem PaymentServiceImpl).
                        // KHÔNG mở cả /api/payment/** — 2 endpoint create-momo
                        // và check-status vẫn phải đăng nhập.
                        .requestMatchers("/api/payment/momo-ipn").permitAll()

                        .anyRequest().authenticated())
                // Thiếu / sai token -> 401 Unauthorized. Mặc định Spring Security
                // trả 403 Forbidden, dễ gây nhầm "đã đăng nhập nhưng không có quyền".
                .exceptionHandling(ex -> ex.authenticationEntryPoint(
                        new HttpStatusEntryPoint(HttpStatus.UNAUTHORIZED)))
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class);

        return http.build();
    }
}
