package com.example.demo.dto.response;

import java.time.LocalDate;

public record BookingPaymentResponse(Long bookingId, LocalDate bookingDate, int amount,
                                     String status, String orderId, boolean momoAvailable) {
}
