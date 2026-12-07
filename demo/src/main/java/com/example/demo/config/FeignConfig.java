package com.example.demo.config;

import org.springframework.cloud.openfeign.EnableFeignClients;
import org.springframework.context.annotation.Configuration;

/**
 * Bật Feign client cho các lời gọi API ngoài.
 *
 * <p>Chỉ quét {@code service.feign} để Feign không vô tình bắt các interface
 * khác trong dự án.
 */
@Configuration
@EnableFeignClients(basePackages = "com.example.demo.service.feign")
public class FeignConfig {
}
