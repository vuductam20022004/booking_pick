package com.example.demo.service.feign;

import com.example.demo.dto.request.MomoCreateApiRequest;
import com.example.demo.dto.request.MomoQueryApiRequest;
import com.example.demo.dto.response.MomoCreateApiResponse;
import com.example.demo.dto.response.MomoQueryApiResponse;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;

/**
 * Feign client gọi cổng thanh toán MoMo.
 *
 * <p>Base URL lấy từ property {@code momo.endpoint} (sandbox hoặc production),
 * nên đổi môi trường không cần sửa code.
 */
@FeignClient(name = "momoClient", url = "${momo.endpoint}")
public interface MomoFeignClient {

    /** Tạo giao dịch, nhận về payUrl / deeplink / qrCodeUrl. */
    @PostMapping(value = "/create", consumes = MediaType.APPLICATION_JSON_VALUE)
    MomoCreateApiResponse createPayment(@RequestBody MomoCreateApiRequest request);

    /** Tra trạng thái giao dịch theo orderId. */
    @PostMapping(value = "/query", consumes = MediaType.APPLICATION_JSON_VALUE)
    MomoQueryApiResponse queryPayment(@RequestBody MomoQueryApiRequest request);
}
