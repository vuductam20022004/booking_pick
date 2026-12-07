package com.example.demo.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Cấu hình tầng web (CORS, interceptor, converter...).
 *
 * <p>Hiện CORS vẫn để ở annotation {@code @CrossOrigin} trên
 * {@code SanController} và {@code FieldController} đúng như trước khi
 * refactor, nên file này chưa bật gì để không thay đổi hành vi.
 *
 * <p>Khi muốn chuyển sang CORS toàn cục: bỏ comment khối bên dưới VÀ xoá
 * annotation {@code @CrossOrigin} ở 2 controller kia (để 2 nơi cùng cấu hình
 * sẽ xung đột). Lưu ý allowedOriginPatterns("*") mở cho TẤT CẢ endpoint,
 * rộng hơn hiện tại.
 */
@Configuration
public class WebMvcConfig implements WebMvcConfigurer {

    // @Override
    // public void addCorsMappings(CorsRegistry registry) {
    //     registry.addMapping("/api/**")
    //             .allowedOriginPatterns("*")
    //             .allowedMethods("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS")
    //             .allowedHeaders("*")
    //             .allowCredentials(false)
    //             .maxAge(3600);
    // }
}
