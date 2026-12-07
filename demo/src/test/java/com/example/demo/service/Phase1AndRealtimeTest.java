package com.example.demo.service;

import com.example.demo.common.ApiResponse;
import com.example.demo.controller.SanController;
import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.entity.Booking;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.exception.GlobalExceptionHandler;
import com.example.demo.repository.CourtAddonRepository;
import com.example.demo.repository.FieldRepository;
import com.example.demo.service.iservice.ISanService;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;

class Phase1AndRealtimeTest {

    @Test
    void pendingPaymentBookingExpiresAfterDeadline() {
        LocalDateTime now = LocalDateTime.of(2026, 12, 6, 10, 0);
        Booking pending = new Booking();
        pending.setStatus(Booking.STATUS_PENDING_PAYMENT);
        pending.setExpiresAt(now.minusMinutes(1));
        assertTrue(pending.isHoldExpiredAt(now));

        pending.setExpiresAt(now.plusMinutes(5));
        assertFalse(pending.isHoldExpiredAt(now));

        Booking confirmed = new Booking();
        confirmed.setStatus(Booking.STATUS_CONFIRMED);
        confirmed.setExpiresAt(now.minusMinutes(10));
        assertFalse(confirmed.isHoldExpiredAt(now));
    }

    @Test
    void pricingRejectsInvalidSlotShapes() {
        PricingServiceImpl pricing = new PricingServiceImpl(
                mock(FieldRepository.class), mock(CourtAddonRepository.class));
        LocalDate tomorrow = LocalDate.now().plusDays(1);

        BookingDetailRequest inverted = slot("Sân 1", LocalTime.of(10, 0), LocalTime.of(9, 0));
        BusinessException ex1 = assertThrows(BusinessException.class,
                () -> pricing.quote(1L, tomorrow, List.of(inverted), List.of()));
        assertEquals(ErrorCode.BAD_REQUEST, ex1.getErrorCode());

        BookingDetailRequest badDuration = slot("Sân 1", LocalTime.of(9, 0), LocalTime.of(9, 20));
        BusinessException ex2 = assertThrows(BusinessException.class,
                () -> pricing.quote(1L, tomorrow, List.of(badDuration), List.of()));
        assertEquals(ErrorCode.BAD_REQUEST, ex2.getErrorCode());

        BookingDetailRequest dup1 = slot("Sân 1", LocalTime.of(9, 0), LocalTime.of(9, 30));
        BookingDetailRequest dup2 = slot("Sân 1", LocalTime.of(9, 0), LocalTime.of(9, 30));
        BusinessException ex3 = assertThrows(BusinessException.class,
                () -> pricing.quote(1L, tomorrow, List.of(dup1, dup2), List.of()));
        assertEquals(ErrorCode.BAD_REQUEST, ex3.getErrorCode());
    }

    @Test
    void sanControllerRejectsNonFiniteCoordinatesWithBadRequest() {
        SanController controller = new SanController(mock(ISanService.class));
        BusinessException ex = assertThrows(BusinessException.class,
                () -> controller.getAllSans(Double.NaN, 105.8, null));
        assertEquals(ErrorCode.BAD_REQUEST, ex.getErrorCode());

        BusinessException exInf = assertThrows(BusinessException.class,
                () -> controller.getAllSans(21.0, 105.8, Double.POSITIVE_INFINITY));
        assertEquals(ErrorCode.BAD_REQUEST, exInf.getErrorCode());
    }

    @Test
    void globalExceptionHandlerHidesInternalErrorDetails() {
        GlobalExceptionHandler handler = new GlobalExceptionHandler();
        ResponseEntity<ApiResponse<Void>> response =
                handler.handleUnexpected(new RuntimeException("secret SQL stack detail"));
        assertEquals(HttpStatus.INTERNAL_SERVER_ERROR, response.getStatusCode());
        assertNotNull(response.getBody());
        assertFalse(response.getBody().getMessage().contains("secret SQL stack detail"));
    }

    @Test
    void realtimeHubTracksSubscribersAndPublishesEvents() {
        RealtimeEventHub hub = new RealtimeEventHub();
        String channel = RealtimeEventHub.clubChannel(99L);
        SseEmitter emitter = hub.subscribe(channel);
        assertEquals(1, hub.subscriberCount(channel));
        hub.publish(channel, "slot_update", Map.of("action", "SLOT_LOCKED"));
        emitter.complete();
        assertNotNull(emitter);
    }

    private static BookingDetailRequest slot(String field, LocalTime start, LocalTime end) {
        BookingDetailRequest d = new BookingDetailRequest();
        d.setFieldId(field);
        d.setTimeStart(start);
        d.setTimeEnd(end);
        return d;
    }
}
