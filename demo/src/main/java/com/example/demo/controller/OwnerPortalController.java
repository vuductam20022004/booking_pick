package com.example.demo.controller;

import com.example.demo.common.ApiResponse;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.security.OwnerPrincipal;
import com.example.demo.service.OwnerPortalService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/**
 * Cổng quản trị dành riêng cho Chủ sân (/api/owner/**).
 * Mọi endpoint đều yêu cầu ROLE_OWNER và khóa phạm vi theo {@link OwnerPrincipal#id()}.
 */
@RestController
@RequestMapping("/api/owner")
public class OwnerPortalController {

    private final OwnerPortalService ownerService;

    public OwnerPortalController(OwnerPortalService ownerService) {
        this.ownerService = ownerService;
    }

    @GetMapping("/dashboard")
    public ResponseEntity<Map<String, Object>> dashboard(
            @AuthenticationPrincipal OwnerPrincipal owner) {
        return ResponseEntity.ok(ownerService.dashboard(requireOwnerId(owner)));
    }

    // --- Cơ sở sân ---

    @GetMapping("/clubs")
    public ResponseEntity<List<Map<String, Object>>> listClubs(
            @AuthenticationPrincipal OwnerPrincipal owner) {
        return ResponseEntity.ok(ownerService.listClubs(requireOwnerId(owner)));
    }

    @PostMapping("/clubs")
    public ResponseEntity<Map<String, Object>> createClub(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @RequestBody OwnerPortalService.ClubPayload payload) {
        return ResponseEntity.ok(ownerService.createClub(requireOwnerId(owner), payload));
    }

    @PutMapping("/clubs/{clubId}")
    public ResponseEntity<Map<String, Object>> updateClub(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId,
            @RequestBody OwnerPortalService.ClubPayload payload) {
        return ResponseEntity.ok(ownerService.updateClub(requireOwnerId(owner), clubId, payload));
    }

    // --- Đơn đặt & Check-in ---

    @GetMapping("/bookings")
    public ResponseEntity<List<Map<String, Object>>> listBookings(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @RequestParam(required = false) Long clubId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) String status,
            @RequestParam(defaultValue = "100") int limit) {
        return ResponseEntity.ok(
                ownerService.listBookings(requireOwnerId(owner), clubId, date, status, limit));
    }

    @PutMapping("/bookings/{bookingId}/check-in")
    public ResponseEntity<Map<String, Object>> checkIn(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long bookingId) {
        return ResponseEntity.ok(ownerService.checkInBooking(requireOwnerId(owner), bookingId));
    }

    @PutMapping("/bookings/{bookingId}/cancel")
    public ResponseEntity<Map<String, Object>> cancelBooking(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long bookingId) {
        return ResponseEntity.ok(ownerService.cancelBooking(requireOwnerId(owner), bookingId));
    }

    @PutMapping("/bookings/{bookingId}/note")
    public ResponseEntity<Map<String, Object>> updateBookingNote(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long bookingId,
            @RequestBody Map<String, String> body) {
        String note = body != null ? body.get("note") : null;
        return ResponseEntity.ok(ownerService.updateBookingNote(requireOwnerId(owner), bookingId, note));
    }

    // --- Sân con & Bảng giá ---

    @GetMapping("/clubs/{clubId}/pricing")
    public ResponseEntity<List<Map<String, Object>>> getClubPricing(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId) {
        return ResponseEntity.ok(ownerService.getClubPricing(requireOwnerId(owner), clubId));
    }

    @PostMapping("/clubs/{clubId}/fields")
    public ResponseEntity<Map<String, Object>> addField(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId,
            @RequestBody OwnerPortalService.AddFieldPayload payload) {
        return ResponseEntity.ok(ownerService.addField(requireOwnerId(owner), clubId, payload));
    }

    @PostMapping("/clubs/{clubId}/time-slots")
    public ResponseEntity<Map<String, Object>> addTimeSlot(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId,
            @RequestBody OwnerPortalService.TimeSlotPayload payload) {
        return ResponseEntity.ok(ownerService.addTimeSlot(requireOwnerId(owner), clubId, payload));
    }

    @PutMapping("/time-slots/{timeSlotId}")
    public ResponseEntity<Map<String, Object>> updateTimeSlot(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long timeSlotId,
            @RequestBody OwnerPortalService.TimeSlotPayload payload) {
        return ResponseEntity.ok(ownerService.updateTimeSlot(requireOwnerId(owner), timeSlotId, payload));
    }

    @DeleteMapping("/time-slots/{timeSlotId}")
    public ResponseEntity<ApiResponse<Void>> deleteTimeSlot(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long timeSlotId) {
        ownerService.deleteTimeSlot(requireOwnerId(owner), timeSlotId);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa khung giá"));
    }

    // --- Dịch vụ đi kèm (Add-ons) ---

    @GetMapping("/clubs/{clubId}/addons")
    public ResponseEntity<List<Map<String, Object>>> listAddons(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId) {
        return ResponseEntity.ok(ownerService.listAddons(requireOwnerId(owner), clubId));
    }

    @PostMapping("/clubs/{clubId}/addons")
    public ResponseEntity<Map<String, Object>> createAddon(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long clubId,
            @RequestBody OwnerPortalService.AddonPayload payload) {
        return ResponseEntity.ok(ownerService.createAddon(requireOwnerId(owner), clubId, payload));
    }

    @PutMapping("/addons/{addonId}")
    public ResponseEntity<Map<String, Object>> updateAddon(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long addonId,
            @RequestBody OwnerPortalService.AddonPayload payload) {
        return ResponseEntity.ok(ownerService.updateAddon(requireOwnerId(owner), addonId, payload));
    }

    @DeleteMapping("/addons/{addonId}")
    public ResponseEntity<ApiResponse<Void>> deleteAddon(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long addonId) {
        ownerService.deleteAddon(requireOwnerId(owner), addonId);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa dịch vụ"));
    }

    // --- Đánh giá khách hàng ---

    @GetMapping("/reviews")
    public ResponseEntity<List<Map<String, Object>>> listReviews(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @RequestParam(required = false) Long clubId) {
        return ResponseEntity.ok(ownerService.listReviews(requireOwnerId(owner), clubId));
    }

    @PutMapping("/reviews/{reviewId}/reply")
    public ResponseEntity<Map<String, Object>> replyReview(
            @AuthenticationPrincipal OwnerPrincipal owner,
            @PathVariable long reviewId,
            @RequestBody Map<String, String> body) {
        String reply = body != null ? body.get("reply") : null;
        return ResponseEntity.ok(ownerService.replyReview(requireOwnerId(owner), reviewId, reply));
    }

    private long requireOwnerId(OwnerPrincipal owner) {
        if (owner == null || owner.id() == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return owner.id();
    }
}
