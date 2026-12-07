package com.example.demo.security;

import com.example.demo.common.Constants;
import com.example.demo.repository.ChuSanRepository;
import io.jsonwebtoken.JwtException;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.security.web.authentication.WebAuthenticationDetailsSource;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * Đọc header Authorization: Bearer ... và nạp Authentication vào SecurityContext.
 * Đổi tên từ {@code JwtFilter}.
 */
public class JwtAuthenticationFilter extends OncePerRequestFilter {

    private static final Logger log = LoggerFactory.getLogger(JwtAuthenticationFilter.class);

    private final JwtTokenProvider jwtTokenProvider;
    private final UserDetailsService userDetailsService;
    private final ChuSanRepository chuSanRepository;

    public JwtAuthenticationFilter(JwtTokenProvider jwtTokenProvider,
                                   UserDetailsService userDetailsService) {
        this(jwtTokenProvider, userDetailsService, null);
    }

    public JwtAuthenticationFilter(JwtTokenProvider jwtTokenProvider,
                                   UserDetailsService userDetailsService,
                                   ChuSanRepository chuSanRepository) {
        this.jwtTokenProvider = jwtTokenProvider;
        this.userDetailsService = userDetailsService;
        this.chuSanRepository = chuSanRepository;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {

        authenticateIfPossible(request);
        chain.doFilter(request, response);
    }

    /**
     * Nạp Authentication nếu token hợp lệ.
     *
     * <p>Token hỏng / hết hạn / sai chữ ký thì CHỈ bỏ qua, request vẫn đi tiếp
     * dưới dạng ẩn danh và để SecurityFilterChain quyết định: endpoint
     * permitAll vẫn chạy bình thường, endpoint cần quyền mới trả 401.
     *
     * <p>LỖI CŨ: {@code extractUsername()} ném {@code JwtException} và exception
     * đó thoát ra khỏi filter, khiến MỌI endpoint — kể cả permitAll như
     * {@code /api/sans} — trả 401 chỉ vì client lỡ gửi kèm một token hết hạn.
     * Trước đây lỗi này bị che vì app hầu như không gửi token cho các API công
     * khai; từ khi client gắn token vào mọi request thì nó lộ ra ngay.
     */
    private void authenticateIfPossible(HttpServletRequest request) {
        String token = resolveToken(request);
        if (token == null || SecurityContextHolder.getContext().getAuthentication() != null) {
            return;
        }

        String username;
        String role;
        Long ownerId;
        try {
            if (!jwtTokenProvider.validateToken(token)) {
                log.debug("Token khong hop le, bo qua xac thuc cho {}", request.getRequestURI());
                return;
            }
            username = jwtTokenProvider.extractUsername(token);
            role = jwtTokenProvider.extractRole(token);
            ownerId = jwtTokenProvider.extractOwnerId(token);
        } catch (JwtException | IllegalArgumentException e) {
            log.debug("Khong doc duoc token cho {}: {}", request.getRequestURI(), e.getMessage());
            return;
        }

        if (username == null) {
            return;
        }

        if (JwtTokenProvider.ROLE_OWNER.equals(role) && ownerId != null) {
            if (chuSanRepository == null || chuSanRepository.existsById(ownerId)) {
                OwnerPrincipal principal = new OwnerPrincipal(ownerId, username);
                UsernamePasswordAuthenticationToken authToken =
                        new UsernamePasswordAuthenticationToken(principal, null, principal.authorities());
                authToken.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));
                SecurityContextHolder.getContext().setAuthentication(authToken);
            }
            return;
        }

        try {
            UserDetails userDetails = userDetailsService.loadUserByUsername(username);
            UsernamePasswordAuthenticationToken authToken = new UsernamePasswordAuthenticationToken(
                    userDetails, null, userDetails.getAuthorities());
            authToken.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));
            SecurityContextHolder.getContext().setAuthentication(authToken);
        } catch (UsernameNotFoundException e) {
            // Token hợp lệ nhưng user đã bị xoá khỏi DB.
            log.debug("Token tro toi user khong ton tai: {}", username);
        }
    }

    private String resolveToken(HttpServletRequest request) {
        String header = request.getHeader(Constants.AUTH_HEADER);
        if (header != null && header.startsWith(Constants.BEARER_PREFIX)) {
            return header.substring(Constants.BEARER_PREFIX_LENGTH);
        }
        return null;
    }
}
