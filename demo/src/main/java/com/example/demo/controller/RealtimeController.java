package com.example.demo.controller;

import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.CommunityGroupService;
import com.example.demo.service.RealtimeEventHub;
import com.example.demo.service.SlotPresenceService;
import com.example.demo.service.iservice.IUserService;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.util.List;
import java.util.Map;

/**
 * Endpoint SSE real-time cho lịch trống sân, chọn/tạm khóa slot, chat 1-1 và chat nhóm.
 */
@RestController
@RequestMapping("/api/realtime")
public class RealtimeController {

    private final RealtimeEventHub eventHub;
    private final IUserService userService;
    private final CommunityGroupService groupService;
    private final SlotPresenceService slotPresenceService;

    public RealtimeController(RealtimeEventHub eventHub,
                              IUserService userService,
                              CommunityGroupService groupService,
                              SlotPresenceService slotPresenceService) {
        this.eventHub = eventHub;
        this.userService = userService;
        this.groupService = groupService;
        this.slotPresenceService = slotPresenceService;
    }

    public record HoldMutationRequest(String clientId,
                                      String bookingDate,
                                      List<SlotPresenceService.SlotRef> slots) {}

    public record HoldReleaseRequest(String clientId,
                                     String bookingDate,
                                     Boolean includeLocked) {}

    /** Kênh công khai theo dõi biến động khung giờ trống của một cơ sở sân. */
    @GetMapping(value = "/clubs/{clubId}/schedule", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter clubSchedule(@PathVariable long clubId) {
        return eventHub.subscribe(RealtimeEventHub.clubChannel(clubId));
    }

    /** Ảnh chụp các slot đang có người chọn hoặc tạm khóa 10 phút theo ngày. */
    @GetMapping("/clubs/{clubId}/holds")
    public Map<String, Object> clubHolds(@PathVariable long clubId,
                                         @RequestParam("date") String bookingDate) {
        return Map.of(
                "clubId", clubId,
                "bookingDate", bookingDate == null ? "" : bookingDate.trim(),
                "holds", slotPresenceService.snapshot(clubId, bookingDate));
    }

    /** Cập nhật danh sách slot người dùng đang chạm chọn (hiển thị ngay cho người khác). */
    @PostMapping("/clubs/{clubId}/holds/select")
    public Map<String, Object> selectClubHolds(@PathVariable long clubId,
                                               @RequestBody HoldMutationRequest request) {
        String bookingDate = request != null && request.bookingDate() != null
                ? request.bookingDate().trim() : "";
        String clientId = request != null ? request.clientId() : "";
        List<SlotPresenceService.SlotRef> slots = request != null && request.slots() != null
                ? request.slots() : List.of();
        SlotPresenceService.SelectResult result = slotPresenceService.updateSelection(
                clubId, bookingDate, clientId, slots);
        return Map.of(
                "clubId", clubId,
                "bookingDate", bookingDate,
                "holds", result.holds(),
                "conflicts", result.conflicts());
    }

    /** Tạm khóa 10 phút khi người dùng bấm "Tiếp theo" (atomic, trả 409 nếu bị trùng). */
    @PostMapping("/clubs/{clubId}/holds/lock")
    public ResponseEntity<Map<String, Object>> lockClubHolds(@PathVariable long clubId,
                                                             @RequestBody HoldMutationRequest request) {
        String bookingDate = request != null && request.bookingDate() != null
                ? request.bookingDate().trim() : "";
        String clientId = request != null ? request.clientId() : "";
        List<SlotPresenceService.SlotRef> slots = request != null && request.slots() != null
                ? request.slots() : List.of();
        SlotPresenceService.LockResult result = slotPresenceService.lockSlots(
                clubId, bookingDate, clientId, slots);
        if (!result.success()) {
            return ResponseEntity.status(HttpStatus.CONFLICT).body(Map.of(
                    "clubId", clubId,
                    "bookingDate", bookingDate,
                    "message", result.message(),
                    "conflicts", result.conflicts(),
                    "holds", result.holds()));
        }
        return ResponseEntity.ok(Map.of(
                "clubId", clubId,
                "bookingDate", bookingDate,
                "holds", result.holds(),
                "expiresAt", result.expiresAt(),
                "ttlMinutes", 10,
                "message", result.message()));
    }

    /** Giải phóng trạng thái đang chọn hoặc tạm khóa khi người dùng hủy/rời màn hình. */
    @PostMapping("/clubs/{clubId}/holds/release")
    public Map<String, Object> releaseClubHolds(@PathVariable long clubId,
                                                @RequestBody HoldReleaseRequest request) {
        String bookingDate = request != null && request.bookingDate() != null
                ? request.bookingDate().trim() : "";
        String clientId = request != null ? request.clientId() : "";
        boolean includeLocked = request == null || request.includeLocked() == null || request.includeLocked();
        List<SlotPresenceService.HoldView> holds = slotPresenceService.releaseClientHolds(
                clubId, bookingDate, clientId, includeLocked);
        return Map.of(
                "clubId", clubId,
                "bookingDate", bookingDate,
                "holds", holds);
    }

    /** Kênh riêng của user đang đăng nhập để nhận tin nhắn 1-1 mới. */
    @GetMapping(value = "/direct", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter directMessages(@AuthenticationPrincipal UserDetails userDetails) {
        User current = requireCurrentUser(userDetails);
        return eventHub.subscribe(RealtimeEventHub.userChannel(current.getId()));
    }

    /** Kênh chat nhóm; kiểm tra thành viên ACTIVE trước khi mở luồng. */
    @GetMapping(value = "/groups/{groupId}", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter groupMessages(@PathVariable long groupId,
                                    @AuthenticationPrincipal UserDetails userDetails) {
        User current = requireCurrentUser(userDetails);
        if (!groupService.isActiveMember(current.getId(), groupId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Hãy tham gia nhóm để theo dõi tin nhắn real-time.");
        }
        return eventHub.subscribe(RealtimeEventHub.groupChannel(groupId));
    }

    private User requireCurrentUser(UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return userService.getByEmail(userDetails.getUsername());
    }
}
