package com.example.demo.service;

import com.example.demo.common.PaymentStatus;
import com.example.demo.config.MomoProperties;
import com.example.demo.dto.request.MomoCreateApiRequest;
import com.example.demo.dto.request.MomoIpnRequest;
import com.example.demo.dto.request.MomoQueryApiRequest;
import com.example.demo.dto.response.BookingPaymentResponse;
import com.example.demo.dto.response.MomoCreateApiResponse;
import com.example.demo.dto.response.MomoQueryApiResponse;
import com.example.demo.dto.response.PaymentCreateResponse;
import com.example.demo.dto.response.PaymentStatusResponse;
import com.example.demo.entity.Booking;
import com.example.demo.entity.PaymentTransaction;
import com.example.demo.event.PaymentSucceededEvent;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.PaymentTransactionRepository;
import com.example.demo.service.feign.MomoFeignClient;
import com.example.demo.service.iservice.IPaymentService;
import com.example.demo.utils.MomoSignatureUtil;
import com.example.demo.utils.StringUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class PaymentServiceImpl implements IPaymentService {

    private static final Logger log = LoggerFactory.getLogger(PaymentServiceImpl.class);
    private static final Pattern ORDER_ID_PATTERN = Pattern.compile("^BOOK_(\\d+)_P?\\d+$");
    // Chỉ kết quả kết thúc mới cho phép thử lại bằng mã giao dịch mới.
    private static final Set<Integer> FAILED_CODES = Set.of(
            98, 1001, 1002, 1003, 1004, 1005, 1006, 1007, 1017, 1026, 4001, 4002, 4100);

    private final MomoProperties momoProperties;
    private final MomoFeignClient momoFeignClient;
    private final PaymentTransactionRepository paymentTransactionRepository;
    private final ApplicationEventPublisher eventPublisher;
    private final BookingRepository bookingRepository;

    public PaymentServiceImpl(MomoProperties momoProperties,
                              MomoFeignClient momoFeignClient,
                              PaymentTransactionRepository paymentTransactionRepository,
                              ApplicationEventPublisher eventPublisher,
                              BookingRepository bookingRepository) {
        this.momoProperties = momoProperties;
        this.momoFeignClient = momoFeignClient;
        this.paymentTransactionRepository = paymentTransactionRepository;
        this.eventPublisher = eventPublisher;
        this.bookingRepository = bookingRepository;
    }

    @Override
    @Transactional(readOnly = true)
    public BookingPaymentResponse bookingPayment(Long bookingId, Long userId) {
        requireUser(userId);
        Booking booking = bookingRepository.findByIdAndUserId(bookingId, userId)
                .orElseThrow(PaymentServiceImpl::bookingNotFound);
        PaymentTransaction payment = paymentFor(bookingId);
        int amount = booking.getTotalPrice();
        return new BookingPaymentResponse(bookingId, booking.getBookingDate(), amount,
                payment == null ? "UNPAID" : statusOf(payment).name(),
                payment == null ? null : payment.getMomoOrderId(),
                isConfigured() && validAmount(amount));
    }

    @Override
    @Transactional
    public PaymentCreateResponse createMomoPayment(String requestedOrderId, Long userId, Long clientAmount) {
        requireUser(userId);
        Long bookingId = extractBookingId(requestedOrderId);
        if (bookingId == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Mã đơn không hợp lệ");
        }
        Booking booking = bookingRepository.lockById(bookingId)
                .filter(row -> userId.equals(row.getUserId()))
                .orElseThrow(PaymentServiceImpl::bookingNotFound);
        PaymentTransaction previous = paymentFor(bookingId);
        if (previous != null && previous.isPaid()) {
            return toCreateResponse(previous);
        }
        if (booking.isHoldExpiredAt(java.time.LocalDateTime.now(BookingSchedule.COURT_ZONE))) {
            if (Booking.STATUS_PENDING_PAYMENT.equals(booking.getStatus())) {
                booking.setStatus(Booking.STATUS_EXPIRED);
                bookingRepository.save(booking);
            }
            throw new BusinessException(ErrorCode.CONFLICT,
                    "Đơn đặt sân đã hết hạn giữ chỗ. Vui lòng đặt lại khung giờ mới.");
        }
        if (!isConfigured()) {
            throw new BusinessException(ErrorCode.PAYMENT_DISABLED);
        }
        if (previous != null && statusOf(previous) == PaymentStatus.PENDING) {
            return toCreateResponse(previous);
        }
        long amount = booking.getTotalPrice();
        if (!validAmount(amount)) {
            throw new BusinessException(ErrorCode.PAYMENT_INVALID_AMOUNT);
        }

        // Sau timeout, giữ nguyên hai mã cho lần thử này dù app gửi mã khác.
        String orderId = "BOOK_" + bookingId + "_P" + (previous == null ? 0 : previous.getId());
        String requestId = UUID.nameUUIDFromBytes(orderId.getBytes(StandardCharsets.UTF_8)).toString();
        String orderInfo = "Thanh toan don dat san " + orderId;
        String rawSignature = MomoSignatureUtil.buildCreateRawSignature(
                momoProperties.getAccessKey(), amount, "", momoProperties.getIpnUrl(), orderId,
                orderInfo, momoProperties.getPartnerCode(), momoProperties.getRedirectUrl(),
                requestId, momoProperties.getRequestType());

        MomoCreateApiRequest apiRequest = MomoCreateApiRequest.builder()
                .partnerCode(momoProperties.getPartnerCode())
                .partnerName(momoProperties.getPartnerName())
                .storeId(momoProperties.getStoreId())
                .requestId(requestId)
                .amount(amount)
                .orderId(orderId)
                .orderInfo(orderInfo)
                .redirectUrl(momoProperties.getRedirectUrl())
                .ipnUrl(momoProperties.getIpnUrl())
                .requestType(momoProperties.getRequestType())
                .extraData("")
                .lang(momoProperties.getLang())
                .signature(MomoSignatureUtil.sign(rawSignature, momoProperties.getSecretKey()))
                .build();

        MomoCreateApiResponse response;
        try {
            response = momoFeignClient.createPayment(apiRequest);
        } catch (Exception e) {
            log.warn("Không gọi được MoMo create cho orderId={}", orderId);
            throw new BusinessException(ErrorCode.PAYMENT_GATEWAY_UNAVAILABLE);
        }
        if (response == null || response.getResultCode() == null) {
            throw new BusinessException(ErrorCode.PAYMENT_GATEWAY_UNAVAILABLE);
        }
        if (!response.isSuccess() && !isFailed(response.getResultCode())) {
            return rejectedCreate(response, orderId);
        }

        PaymentTransaction transaction = new PaymentTransaction();
        transaction.setBookingId(bookingId);
        transaction.setMomoOrderId(orderId);
        transaction.setMomoRequestId(requestId);
        transaction.setAmount(amount);
        transaction.setResultCode(response.getResultCode());
        transaction.setMessage(response.getMessage());
        if (!response.isSuccess()) {
            transaction.setStatus(PaymentStatus.FAILED);
            paymentTransactionRepository.save(transaction);
            return rejectedCreate(response, orderId);
        }
        if (!matchesPayment(transaction, response.getOrderId(), response.getAmount(), response.getPartnerCode())) {
            throw new BusinessException(ErrorCode.PAYMENT_GATEWAY_UNAVAILABLE);
        }
        transaction.setPayUrl(response.getPayUrl());
        transaction.setDeeplink(response.getDeeplink());
        transaction.setQrCodeUrl(response.getQrCodeUrl());
        paymentTransactionRepository.save(transaction);
        return toCreateResponse(transaction);
    }

    @Override
    @Transactional
    public PaymentStatusResponse checkStatus(String orderId, Long userId) {
        requireUser(userId);
        Long bookingId = extractBookingId(orderId);
        if (bookingId == null || bookingRepository.lockById(bookingId)
                .filter(booking -> userId.equals(booking.getUserId())).isEmpty()) {
            return PaymentStatusResponse.pending(orderId, "Chưa có giao dịch nào cho mã đơn này");
        }
        // Các bản app cũ poll bằng mã đã gửi khi tạo thanh toán.
        PaymentTransaction transaction = paymentTransactionRepository.findByMomoOrderId(orderId)
                .filter(row -> bookingId.equals(row.getBookingId()))
                .orElseGet(() -> paymentFor(bookingId));
        if (transaction == null) {
            return PaymentStatusResponse.pending(orderId, "Chưa có giao dịch nào cho mã đơn này");
        }
        if (statusOf(transaction) == PaymentStatus.PENDING && isConfigured()) {
            queryMomoAndUpdate(transaction);
        }
        return new PaymentStatusResponse(transaction.isPaid(), statusOf(transaction),
                transaction.getMomoOrderId(), transaction.getAmount(), transaction.getMessage());
    }

    private void queryMomoAndUpdate(PaymentTransaction transaction) {
        String orderId = transaction.getMomoOrderId();
        String requestId = UUID.randomUUID().toString();
        String rawSignature = MomoSignatureUtil.buildQueryRawSignature(
                momoProperties.getAccessKey(), orderId, momoProperties.getPartnerCode(), requestId);
        MomoQueryApiRequest apiRequest = MomoQueryApiRequest.builder()
                .partnerCode(momoProperties.getPartnerCode())
                .requestId(requestId)
                .orderId(orderId)
                .lang(momoProperties.getLang())
                .signature(MomoSignatureUtil.sign(rawSignature, momoProperties.getSecretKey()))
                .build();
        MomoQueryApiResponse response;
        try {
            response = momoFeignClient.queryPayment(apiRequest);
        } catch (Exception e) {
            log.warn("Không tra được trạng thái MoMo cho orderId={}", orderId);
            return;
        }
        if (response != null
                && matchesPayment(transaction, response.getOrderId(), response.getAmount(), response.getPartnerCode())) {
            applyResult(transaction, response.getResultCode(), response.getMessage(), response.getTransId());
        }
    }

    @Override
    @Transactional
    public boolean handleIpn(MomoIpnRequest request) {
        if (!isConfigured() || !momoProperties.getPartnerCode().equals(request.getPartnerCode())) {
            return false;
        }
        String rawSignature = MomoSignatureUtil.buildIpnRawSignature(
                momoProperties.getAccessKey(), request.getAmount(), request.getExtraData(), request.getMessage(),
                request.getOrderId(), request.getOrderInfo(), request.getOrderType(), request.getPartnerCode(),
                request.getPayType(), request.getRequestId(), request.getResponseTime(), request.getResultCode(),
                request.getTransId());
        if (!MomoSignatureUtil.verify(rawSignature, momoProperties.getSecretKey(), request.getSignature())) {
            return false;
        }

        Long bookingId = extractBookingId(request.getOrderId());
        if (bookingId == null || bookingRepository.lockById(bookingId).isEmpty()) {
            return false;
        }
        PaymentTransaction transaction = paymentTransactionRepository.findByMomoOrderId(request.getOrderId())
                .filter(row -> bookingId.equals(row.getBookingId()) && row.getAmount().equals(request.getAmount()))
                .orElse(null);
        if (transaction == null) {
            return false;
        }
        if (statusOf(transaction) == PaymentStatus.PENDING) {
            applyResult(transaction, request.getResultCode(), request.getMessage(), request.getTransId());
        }
        return true;
    }

    private void applyResult(PaymentTransaction transaction, Integer resultCode, String message, Long transId) {
        boolean paid = Integer.valueOf(0).equals(resultCode);
        if (!paid && !isFailed(resultCode)) {
            return;
        }
        transaction.setStatus(paid ? PaymentStatus.PAID : PaymentStatus.FAILED);
        transaction.setResultCode(resultCode);
        transaction.setMessage(message);
        if (transId != null) {
            transaction.setMomoTransId(String.valueOf(transId));
        }
        paymentTransactionRepository.save(transaction);
        if (paid) {
            bookingRepository.findById(transaction.getBookingId()).ifPresent(booking -> {
                booking.setStatus(Booking.STATUS_CONFIRMED);
                booking.setExpiresAt(null);
                bookingRepository.save(booking);
            });
            eventPublisher.publishEvent(new PaymentSucceededEvent(transaction.getMomoOrderId(),
                    transaction.getBookingId(), transaction.getAmount()));
        }
    }

    private boolean matchesPayment(PaymentTransaction payment, String orderId, Long amount, String partnerCode) {
        return payment.getMomoOrderId().equals(orderId) && payment.getAmount().equals(amount)
                && momoProperties.getPartnerCode().equals(partnerCode);
    }

    private PaymentTransaction paymentFor(Long bookingId) {
        List<PaymentTransaction> payments = paymentTransactionRepository.findByBookingIdOrderByIdDesc(bookingId);
        return payments.stream().filter(PaymentTransaction::isPaid).findFirst()
                .orElseGet(() -> payments.stream().filter(row -> statusOf(row) == PaymentStatus.PENDING)
                        .findFirst().orElse(payments.isEmpty() ? null : payments.get(0)));
    }

    private static PaymentStatus statusOf(PaymentTransaction payment) {
        // Các phiên bản cũ ghi FAILED cho cả mã chưa kết thúc, ví dụ 7000.
        return payment.getStatus() == PaymentStatus.FAILED && !isFailed(payment.getResultCode())
                ? PaymentStatus.PENDING : payment.getStatus();
    }

    private static boolean isFailed(Integer resultCode) {
        return resultCode != null && FAILED_CODES.contains(resultCode);
    }

    private boolean isConfigured() {
        return momoProperties.isEnabled() && !StringUtils.isBlank(momoProperties.getPartnerCode())
                && !StringUtils.isBlank(momoProperties.getAccessKey())
                && !StringUtils.isBlank(momoProperties.getSecretKey());
    }

    private boolean validAmount(long amount) {
        return amount >= momoProperties.getMinAmount() && amount <= momoProperties.getMaxAmount();
    }

    private static void requireUser(Long userId) {
        if (userId == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
    }

    private static BusinessException bookingNotFound() {
        return new BusinessException(ErrorCode.NOT_FOUND, "Không tìm thấy đơn đặt sân");
    }

    private static Long extractBookingId(String orderId) {
        if (orderId == null || orderId.length() > 100) {
            return null;
        }
        Matcher matcher = ORDER_ID_PATTERN.matcher(orderId);
        try {
            return matcher.matches() ? Long.valueOf(matcher.group(1)) : null;
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static PaymentCreateResponse rejectedCreate(MomoCreateApiResponse response, String orderId) {
        return PaymentCreateResponse.builder().resultCode(response.getResultCode())
                .message(response.getMessage()).orderId(orderId).build();
    }

    private static PaymentCreateResponse toCreateResponse(PaymentTransaction transaction) {
        PaymentCreateResponse.PaymentCreateResponseBuilder response = PaymentCreateResponse.builder()
                .resultCode(0).message(transaction.getMessage()).orderId(transaction.getMomoOrderId())
                .amount(transaction.getAmount()).status(statusOf(transaction));
        if (!transaction.isPaid()) {
            response.qrCodeUrl(transaction.getQrCodeUrl())
                    .deeplink(transaction.getDeeplink()).payUrl(transaction.getPayUrl());
        }
        return response.build();
    }
}
