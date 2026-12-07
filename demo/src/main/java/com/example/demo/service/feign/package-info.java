/**
 * Feign client - nơi khai báo lời gọi sang các service HTTP bên ngoài.
 *
 * <p>Hiện có:
 * <ul>
 *   <li>{@link com.example.demo.service.feign.MomoFeignClient} — cổng thanh
 *       toán MoMo ({@code /create}, {@code /query}).</li>
 * </ul>
 *
 * <p>OpenFeign được bật ở {@link com.example.demo.config.FeignConfig} và chỉ
 * quét đúng package này.
 *
 * <p>Thêm một client mới:
 *
 * <pre>
 * &#64;FeignClient(name = "smsClient", url = "${sms.endpoint}")
 * public interface SmsFeignClient {
 *
 *     &#64;PostMapping("/send")
 *     SmsResponse send(&#64;RequestBody SmsRequest request);
 * }
 * </pre>
 *
 * <p>Quy ước: DTO của API ngoài đặt ở {@code dto/request} và
 * {@code dto/response} với hậu tố {@code ApiRequest} / {@code ApiResponse} để
 * phân biệt với DTO của API mình.
 */
package com.example.demo.service.feign;
