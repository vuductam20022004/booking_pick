package com.example.demo.controller;

import com.example.demo.dto.request.RecurringBookingRequest;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.RecurringBookingService;
import com.example.demo.service.iservice.IUserService;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/bookings/recurring")
public class RecurringBookingController {
    private final RecurringBookingService series;
    private final IUserService users;

    public RecurringBookingController(RecurringBookingService series, IUserService users) {
        this.series = series;
        this.users = users;
    }

    @PostMapping("/quote")
    public RecurringBookingService.Preview quote(@Valid @RequestBody RecurringBookingRequest request,
                                                  @AuthenticationPrincipal UserDetails user) {
        requireUser(user);
        return series.quote(request);
    }

    @PostMapping
    public RecurringBookingService.Receipt create(@Valid @RequestBody RecurringBookingRequest request,
                                                   @RequestHeader("Idempotency-Key") String key,
                                                   @AuthenticationPrincipal UserDetails user) {
        return series.create(request, requireUser(user), key);
    }

    private long requireUser(UserDetails user) {
        if (user == null) throw new BusinessException(ErrorCode.UNAUTHORIZED);
        return users.getByEmail(user.getUsername()).getId();
    }
}
