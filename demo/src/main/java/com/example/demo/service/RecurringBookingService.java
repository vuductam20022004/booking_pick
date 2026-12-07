package com.example.demo.service;

import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.request.BookingRequest;
import com.example.demo.dto.request.RecurringBookingRequest;
import com.example.demo.dto.response.BookingQuoteResponse;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.FieldRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.IPricingService;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class RecurringBookingService {
    private static final int MAX_WEEKS = 26;

    private final BookingSchedule schedule;
    private final FieldRepository fields;
    private final UserRepository users;
    private final IPricingService pricing;
    private final BookingServiceImpl bookings;
    private final JdbcTemplate jdbc;
    private final ObjectMapper json;
    private final RealtimeEventHub eventHub;

    public RecurringBookingService(BookingSchedule schedule, FieldRepository fields, UserRepository users,
                                   IPricingService pricing, BookingServiceImpl bookings, JdbcTemplate jdbc,
                                   ObjectMapper json) {
        this(schedule, fields, users, pricing, bookings, jdbc, json, null);
    }

    @Autowired
    public RecurringBookingService(BookingSchedule schedule, FieldRepository fields, UserRepository users,
                                   IPricingService pricing, BookingServiceImpl bookings, JdbcTemplate jdbc,
                                   ObjectMapper json, RealtimeEventHub eventHub) {
        this.schedule = schedule;
        this.fields = fields;
        this.users = users;
        this.pricing = pricing;
        this.bookings = bookings;
        this.jdbc = jdbc;
        this.json = json;
        this.eventHub = eventHub;
    }

    @Transactional(readOnly = true)
    public Preview quote(RecurringBookingRequest request) {
        return plan(request).preview();
    }

    @Transactional
    public Receipt create(RecurringBookingRequest request, long userId, String key) {
        if (key == null || !key.matches("[a-zA-Z0-9_-]{1,100}") || blank(request.fieldName())
                || blank(request.expectedQuote())) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Cần báo giá và khóa xác nhận cho chuỗi đặt sân");
        }
        users.findByIdForUpdate(userId).orElseThrow(() -> new BusinessException(ErrorCode.UNAUTHORIZED));

        String fingerprint = digest(encode(request));
        var previous = jdbc.query("""
                SELECT request_hash, receipt_json FROM dbo.booking_series
                WHERE user_id = ? AND idempotency_key = ?
                """, (rs, n) -> new Stored(rs.getString(1), rs.getString(2)), userId, key);
        if (!previous.isEmpty()) {
            Stored stored = previous.getFirst();
            if (!fingerprint.equals(stored.hash())) {
                throw new BusinessException(ErrorCode.CONFLICT, "Khóa đã dùng cho một chuỗi đặt sân khác");
            }
            try {
                return json.readValue(stored.receipt(), Receipt.class);
            } catch (JsonProcessingException e) {
                throw new IllegalStateException("Invalid booking series receipt", e);
            }
        }

        schedule.lockCourt(request.clubId());
        Planned planned = plan(request);
        Preview preview = planned.preview();
        if (!preview.conflicts().isEmpty()) {
            String days = preview.conflicts().stream().map(LocalDate::toString).collect(Collectors.joining(", "));
            throw new BusinessException(ErrorCode.BOOKING_SLOT_TAKEN, "Khung giờ đã bận vào ngày " + days);
        }
        if (!request.expectedQuote().equals(preview.quoteCode())) {
            throw new BusinessException(ErrorCode.BOOKING_PRICE_CHANGED);
        }

        var received = new ArrayList<ReservedDay>();
        for (BookingQuoteResponse quote : planned.quotes()) {
            var bookingRequest = new BookingRequest();
            bookingRequest.setBookingDate(quote.getBookingDate());
            bookingRequest.setClubId(request.clubId());
            bookingRequest.setPaymentMethod("LATER");
            bookingRequest.setDetails(planned.slots());
            var saved = bookings.savePricedBooking(bookingRequest, userId, quote);
            received.add(new ReservedDay(saved.getId(), saved.getBookingDate(), saved.getTotalPrice()));
        }
        Receipt receipt = new Receipt(UUID.randomUUID().toString(), preview.totalPrice(), List.copyOf(received));
        jdbc.update("""
                INSERT INTO dbo.booking_series (series_id, user_id, idempotency_key, request_hash, receipt_json)
                VALUES (?, ?, ?, ?, ?)
                """, receipt.id(), userId, key, fingerprint, encode(receipt));
        if (eventHub != null) {
            eventHub.publishAfterCommit(
                    RealtimeEventHub.clubChannel(request.clubId()),
                    "slot_update",
                    Map.of(
                            "action", "SLOT_LOCKED",
                            "clubId", request.clubId(),
                            "bookingDate", ""
                    ));
        }
        return receipt;
    }

    private Planned plan(RecurringBookingRequest request) {
        var dates = dates(request, LocalDateTime.now(BookingSchedule.COURT_ZONE));
        LocalTime end = request.timeStart().plusMinutes(request.durationMinutes());
        var fieldNames = blank(request.fieldName())
                ? fields.getPriceSanById(request.clubId()).stream().map(row -> (String) row[0])
                        .filter(Objects::nonNull).distinct().sorted().toList()
                : List.of(request.fieldName().strip());

        Planned best = null;
        for (String field : fieldNames) {
            var conflicts = schedule.conflicts(request.clubId(), field, dates, request.timeStart(), end);
            if (best != null && conflicts.size() >= best.preview().conflicts().size()) continue;

            var slots = slots(field, request.timeStart(), end);
            List<BookingQuoteResponse> quotes;
            try {
                quotes = dates.stream().map(day -> pricing.quote(request.clubId(), day, slots, List.of())).toList();
            } catch (BusinessException e) {
                if (e.getErrorCode() != ErrorCode.PRICE_NOT_CONFIGURED) throw e;
                continue;
            }
            var occurrences = quotes.stream().map(quote -> new PricedDay(quote.getBookingDate(), quote.getTotalPrice())).toList();
            long total = occurrences.stream().mapToLong(PricedDay::totalPrice).sum();
            String code = digest(encode(List.of(request.clubId(), field, request.firstDate(), request.untilDate(),
                    request.timeStart(), request.durationMinutes(), occurrences)));
            best = new Planned(new Preview(request.clubId(), field, request.firstDate(), request.untilDate(),
                    request.timeStart(), end, request.durationMinutes(), total, code, occurrences, conflicts), slots, quotes);
            if (conflicts.isEmpty()) break;
        }
        if (best == null) throw new BusinessException(ErrorCode.PRICE_NOT_CONFIGURED);
        return best;
    }

    static List<LocalDate> dates(RecurringBookingRequest request, LocalDateTime now) {
        LocalDate first = request.firstDate();
        LocalDate until = request.untilDate();
        LocalTime start = request.timeStart();
        int duration = request.durationMinutes();
        if (first == null || until == null || start == null || first.plusWeeks(1).isAfter(until)
                || !until.isBefore(first.plusWeeks(MAX_WEEKS))) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Chọn lịch hằng tuần có từ 2 đến 26 buổi");
        }
        if (!first.atTime(start).isAfter(now) || start.getMinute() % 30 != 0 || start.getSecond() != 0
                || start.getNano() != 0 || duration < 30 || duration > 240 || duration % 30 != 0
                || !start.plusMinutes(duration).isAfter(start)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Chọn khung giờ tương lai theo ô 30 phút, tối đa 4 giờ và trong cùng ngày");
        }
        var dates = new ArrayList<LocalDate>();
        for (LocalDate day = first; !day.isAfter(until); day = day.plusWeeks(1)) dates.add(day);
        return dates;
    }

    private static List<BookingDetailRequest> slots(String field, LocalTime start, LocalTime end) {
        var slots = new ArrayList<BookingDetailRequest>();
        for (LocalTime cursor = start; cursor.isBefore(end); cursor = cursor.plusMinutes(30)) {
            var slot = new BookingDetailRequest();
            slot.setFieldId(field);
            slot.setTimeStart(cursor);
            slot.setTimeEnd(cursor.plusMinutes(30));
            slots.add(slot);
        }
        return slots;
    }

    private String encode(Object data) {
        try {
            return json.writeValueAsString(data);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Cannot encode recurring booking", e);
        }
    }

    private static String digest(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static boolean blank(String value) {
        return value == null || value.isBlank();
    }

    public record Preview(Long clubId, String fieldName, LocalDate firstDate, LocalDate untilDate,
                          LocalTime timeStart, LocalTime timeEnd, int durationMinutes, long totalPrice,
                          String quoteCode, List<PricedDay> occurrences, List<LocalDate> conflicts) {}
    public record PricedDay(LocalDate date, long totalPrice) {}
    public record ReservedDay(Long bookingId, LocalDate date, int totalPrice) {}
    public record Receipt(String id, long totalPrice, List<ReservedDay> bookings) {}
    private record Stored(String hash, String receipt) {}
    private record Planned(Preview preview, List<BookingDetailRequest> slots, List<BookingQuoteResponse> quotes) {}
}
