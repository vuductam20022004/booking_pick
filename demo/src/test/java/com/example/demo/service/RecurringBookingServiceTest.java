package com.example.demo.service;

import com.example.demo.dto.request.RecurringBookingRequest;
import com.example.demo.exception.BusinessException;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;

import static org.junit.jupiter.api.Assertions.*;

class RecurringBookingServiceTest {
    private final LocalDate first = LocalDate.of(2030, 1, 2);
    private final LocalDateTime now = first.atTime(11, 0);

    @Test
    void expandsSameWeekdayThroughInclusiveEndDate() {
        var request = new RecurringBookingRequest(1L, "A1", first, first.plusWeeks(8), LocalTime.of(19, 0), 90, null);
        var dates = RecurringBookingService.dates(request, now);
        assertEquals(9, dates.size());
        assertEquals(first.plusWeeks(8), dates.getLast());
        assertTrue(dates.stream().allMatch(day -> day.getDayOfWeek() == first.getDayOfWeek()));
    }

    @Test
    void rejectsPastStartNonSlotTimesAndTooManyWeeks() {
        assertThrows(BusinessException.class, () -> RecurringBookingService.dates(
                new RecurringBookingRequest(1L, "A1", first, first.plusWeeks(3), LocalTime.of(10, 0), 60, null), now));
        assertThrows(BusinessException.class, () -> RecurringBookingService.dates(
                new RecurringBookingRequest(1L, "A1", first, first.plusWeeks(3), LocalTime.of(19, 5), 60, null), now));
        assertThrows(BusinessException.class, () -> RecurringBookingService.dates(
                new RecurringBookingRequest(1L, "A1", first, first.plusWeeks(26), LocalTime.of(19, 0), 60, null), now));
    }
}
