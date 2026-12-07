package com.example.demo.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.SignatureAlgorithm;

import java.util.Date;
import java.util.HashMap;
import java.util.Map;

/**
 * JWT riêng cho chủ sân (static util, không phải Spring bean).
 *
 * <p>ĐÃ SỬA - thời hạn token: biểu thức {@code 1000 * 60 * 60 * 5000000} ở code
 * cũ là phép nhân toàn số {@code int} nên BỊ TRÀN và cho ra giá trị ÂM, tức token
 * sinh ra đã hết hạn ngay lập tức. Nay dùng {@link #EXPIRATION_MS} = 5 tiếng.
 *
 * <p>CẢNH BÁO - secret: đang hard-code trong source. Nên đưa ra
 * application.properties / biến môi trường như {@link JwtTokenProvider}.
 */
public final class ChuSanJwtUtil {

    private ChuSanJwtUtil() {
    }

    /** Key chuẩn 64 ký tự, KHÔNG xuống dòng. */
    public static final String SECRET_KEY =
            "uV6mCq2T2GwE2BmTn2yWMqgZcQ8Bv4l0N7YYJp1FyplB1sM0EwD2x3SEpugO9Ry4mB50tqbQ8VgkPfyhQ+9qXw==";

    /**
     * Thời hạn token chủ sân: 5 tiếng.
     * Lưu ý phải có hậu tố {@code L} ở từng số hạng, nếu không phép nhân chạy
     * trong phạm vi {@code int} và tràn số (đúng lỗi của code cũ).
     */
    public static final long EXPIRATION_MS = 5L * 60L * 60L * 1000L;

    private static final String CLAIM_USER_ID = "userId";
    private static final String CLAIM_EMAIL = "email";

    /** Tạo token cho chủ sân. */
    public static String generateToken(Long userId, String email) {
        long now = System.currentTimeMillis();

        Map<String, Object> claims = new HashMap<>();
        claims.put(CLAIM_USER_ID, userId);
        claims.put(CLAIM_EMAIL, email);

        return Jwts.builder()
                .setClaims(claims)
                .setSubject(email)
                .setIssuedAt(new Date(now))
                .setExpiration(new Date(now + EXPIRATION_MS))
                .signWith(SignatureAlgorithm.HS512, SECRET_KEY)
                .compact();
    }

    /** Lấy email từ token, null nếu token sai. */
    public static String extractEmail(String token) {
        Claims claims = getClaims(token);
        return claims == null ? null : claims.getSubject();
    }

    /** Lấy userId từ token, null nếu token sai. */
    public static Long extractUserId(String token) {
        Claims claims = getClaims(token);
        return claims == null ? null : claims.get(CLAIM_USER_ID, Long.class);
    }

    private static Claims getClaims(String token) {
        try {
            return Jwts.parser()
                    .setSigningKey(SECRET_KEY)
                    .parseClaimsJws(token)
                    .getBody();
        } catch (Exception e) {
            return null;
        }
    }
}
