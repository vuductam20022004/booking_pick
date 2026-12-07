package com.example.demo.service;

import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.request.BookingRequest;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.BookingDetailRepository;
import com.example.demo.repository.SanRepository;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;

@Service
public class BookingSchedule {
    public static final ZoneId COURT_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final SanRepository clubs;
    private final BookingDetailRepository details;

    public BookingSchedule(SanRepository clubs, BookingDetailRepository details) {
        this.clubs = clubs;
        this.details = details;
    }

    void lockCourt(Long clubId) {
        clubs.findByIdForBooking(clubId).orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND));
    }

    void requireAvailable(BookingRequest request) {
        var requested = request.getDetails();
        LocalDateTime now = LocalDateTime.now(COURT_ZONE);
        var booked = details.findForCourtDay(request.getClubId(), request.getBookingDate(), now);
        for (int i = 0; i < requested.size(); i++) {
            BookingDetailRequest slot = requested.get(i);
            if (slot.getTimeStart() == null || slot.getTimeEnd() == null
                    || !slot.getTimeStart().isBefore(slot.getTimeEnd())) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "Khung đặt sân phải kết thúc sau giờ bắt đầu");
            }
            if (request.getBookingDate() != null
                    && !request.getBookingDate().atTime(slot.getTimeStart()).isAfter(now)) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "Không thể đặt khung giờ đã qua");
            }
            for (BookingDetailRequest previous : requested.subList(0, i)) {
                if (slot.getFieldId().equalsIgnoreCase(previous.getFieldId())
                        && overlaps(slot, previous.getTimeStart(), previous.getTimeEnd())) {
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "Các khung giờ đã chọn bị trùng nhau");
                }
            }
            if (booked.stream().anyMatch(row -> slot.getFieldId().equalsIgnoreCase(row.getFieldId())
                    && overlaps(slot, row.getTimeStart(), row.getTimeEnd()))) {
                throw new BusinessException(ErrorCode.BOOKING_SLOT_TAKEN);
            }
        }
    }

    List<LocalDate> conflicts(Long clubId, String field, List<LocalDate> dates, LocalTime start, LocalTime end) {
        return details.findConflictingDates(clubId, field, dates, start, end, LocalDateTime.now(COURT_ZONE)).stream()
                .map(LocalDate::parse).sorted().toList();
    }

    private static boolean overlaps(BookingDetailRequest slot, LocalTime start, LocalTime end) {
        return start != null && end != null && slot.getTimeStart().isBefore(end) && start.isBefore(slot.getTimeEnd());
    }
}
