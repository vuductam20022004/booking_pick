package com.example.demo.utils;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.InvalidKeyException;
import java.security.NoSuchAlgorithmException;

/**
 * Ký và kiểm tra chữ ký HMAC-SHA256 theo đặc tả MoMo v2.
 *
 * <p>QUY TẮC SỐNG CÒN: chuỗi raw phải đúng THỨ TỰ ALPHABET của tên tham số và
 * đúng từng ký tự. Thiếu/thừa một field hay đổi thứ tự là MoMo trả
 * {@code resultCode 21} (sai chữ ký) và không có cách nào debug ngoài việc so
 * lại chuỗi raw. Vì vậy mỗi hàm dưới đây ghi rõ thứ tự field.
 */
public final class MomoSignatureUtil {

    private MomoSignatureUtil() {
    }

    private static final String HMAC_SHA256 = "HmacSHA256";

    /**
     * Chuỗi raw cho API tạo giao dịch ({@code /v2/gateway/api/create}).
     *
     * <p>Thứ tự: accessKey, amount, extraData, ipnUrl, orderId, orderInfo,
     * partnerCode, redirectUrl, requestId, requestType.
     */
    public static String buildCreateRawSignature(
            String accessKey, long amount, String extraData, String ipnUrl,
            String orderId, String orderInfo, String partnerCode,
            String redirectUrl, String requestId, String requestType) {

        return "accessKey=" + accessKey
                + "&amount=" + amount
                + "&extraData=" + extraData
                + "&ipnUrl=" + ipnUrl
                + "&orderId=" + orderId
                + "&orderInfo=" + orderInfo
                + "&partnerCode=" + partnerCode
                + "&redirectUrl=" + redirectUrl
                + "&requestId=" + requestId
                + "&requestType=" + requestType;
    }

    /**
     * Chuỗi raw cho API tra trạng thái ({@code /v2/gateway/api/query}).
     *
     * <p>Thứ tự: accessKey, orderId, partnerCode, requestId.
     */
    public static String buildQueryRawSignature(
            String accessKey, String orderId, String partnerCode, String requestId) {

        return "accessKey=" + accessKey
                + "&orderId=" + orderId
                + "&partnerCode=" + partnerCode
                + "&requestId=" + requestId;
    }

    /**
     * Chuỗi raw để kiểm tra chữ ký của IPN do MoMo gửi tới.
     *
     * <p>Thứ tự: accessKey, amount, extraData, message, orderId, orderInfo,
     * orderType, partnerCode, payType, requestId, responseTime, resultCode,
     * transId.
     */
    public static String buildIpnRawSignature(
            String accessKey, Long amount, String extraData, String message,
            String orderId, String orderInfo, String orderType, String partnerCode,
            String payType, String requestId, Long responseTime, Integer resultCode,
            Long transId) {

        return "accessKey=" + accessKey
                + "&amount=" + nullToEmpty(amount)
                + "&extraData=" + nullToEmpty(extraData)
                + "&message=" + nullToEmpty(message)
                + "&orderId=" + nullToEmpty(orderId)
                + "&orderInfo=" + nullToEmpty(orderInfo)
                + "&orderType=" + nullToEmpty(orderType)
                + "&partnerCode=" + nullToEmpty(partnerCode)
                + "&payType=" + nullToEmpty(payType)
                + "&requestId=" + nullToEmpty(requestId)
                + "&responseTime=" + nullToEmpty(responseTime)
                + "&resultCode=" + nullToEmpty(resultCode)
                + "&transId=" + nullToEmpty(transId);
    }

    /** HMAC-SHA256 của {@code data} với {@code secretKey}, trả về hex lowercase. */
    public static String sign(String data, String secretKey) {
        try {
            Mac mac = Mac.getInstance(HMAC_SHA256);
            mac.init(new SecretKeySpec(secretKey.getBytes(StandardCharsets.UTF_8), HMAC_SHA256));
            return toHex(mac.doFinal(data.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException | InvalidKeyException e) {
            throw new IllegalStateException("Khong ky duoc chu ky MoMo", e);
        }
    }

    /**
     * So chữ ký theo kiểu hằng thời gian (constant-time) để không rò rỉ thông
     * tin qua thời gian so sánh.
     */
    public static boolean verify(String data, String secretKey, String expectedSignature) {
        if (expectedSignature == null) {
            return false;
        }
        return constantTimeEquals(sign(data, secretKey), expectedSignature);
    }

    private static boolean constantTimeEquals(String a, String b) {
        if (a.length() != b.length()) {
            return false;
        }
        int diff = 0;
        for (int i = 0; i < a.length(); i++) {
            diff |= a.charAt(i) ^ b.charAt(i);
        }
        return diff == 0;
    }

    private static String toHex(byte[] bytes) {
        StringBuilder hex = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) {
            hex.append(String.format("%02x", b));
        }
        return hex.toString();
    }

    private static String nullToEmpty(Object value) {
        return value == null ? "" : value.toString();
    }
}
