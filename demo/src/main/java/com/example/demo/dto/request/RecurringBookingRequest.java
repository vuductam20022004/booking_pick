package com.example.demo.dto.request;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.time.LocalTime;

public record RecurringBookingRequest(
        @NotNull @Positive Long clubId,
        @Size(max = 100) String fieldName,
        @NotNull LocalDate firstDate,
        @NotNull LocalDate untilDate,
        @NotNull LocalTime timeStart,
        @Min(30) @Max(240) int durationMinutes,
        @Size(max = 64) String expectedQuote) {}
