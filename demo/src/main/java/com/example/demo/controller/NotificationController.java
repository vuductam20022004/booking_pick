package com.example.demo.controller;

import com.example.demo.common.ApiResponse;
import com.example.demo.dto.response.NotificationResponse;
import com.example.demo.entity.Notification;
import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.NotificationRepository;
import com.example.demo.service.iservice.IUserService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Thông báo của người dùng đang đăng nhập (/api/notifications).
 * Danh tính luôn lấy từ JWT để tránh đọc/sửa thông báo của người khác.
 */
@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    private final NotificationRepository notificationRepository;
    private final IUserService userService;

    public NotificationController(NotificationRepository notificationRepository,
                                  IUserService userService) {
        this.notificationRepository = notificationRepository;
        this.userService = userService;
    }

    /** GET /api/notifications — danh sách thông báo mới nhất của user hiện tại. */
    @GetMapping
    public ResponseEntity<List<NotificationResponse>> getMyNotifications(
            @AuthenticationPrincipal UserDetails userDetails) {
        User current = requireCurrentUser(userDetails);
        List<NotificationResponse> items = notificationRepository
                .findByUserIdOrderByCreatedAtDesc(current.getId())
                .stream()
                .map(NotificationResponse::from)
                .toList();
        return ResponseEntity.ok(items);
    }

    /** PUT /api/notifications/{id}/read — đánh dấu 1 thông báo đã đọc. */
    @PutMapping("/{id}/read")
    public ResponseEntity<ApiResponse<Void>> markAsRead(
            @PathVariable Long id,
            @AuthenticationPrincipal UserDetails userDetails) {
        User current = requireCurrentUser(userDetails);
        Notification notification = notificationRepository.findById(id)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND,
                        "Không tìm thấy thông báo."));
        if (notification.getUser() == null || !current.getId().equals(notification.getUser().getId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền cập nhật thông báo này.");
        }
        if (!notification.isRead()) {
            notification.setRead(true);
            notificationRepository.save(notification);
        }
        return ResponseEntity.ok(ApiResponse.success("Đã xem"));
    }

    /** PUT /api/notifications/read-all — đánh dấu tất cả thông báo của user đã đọc. */
    @PutMapping("/read-all")
    public ResponseEntity<ApiResponse<Void>> markAllAsRead(
            @AuthenticationPrincipal UserDetails userDetails) {
        User current = requireCurrentUser(userDetails);
        List<Notification> unread = notificationRepository
                .findByUserIdOrderByCreatedAtDesc(current.getId())
                .stream()
                .filter(n -> !n.isRead())
                .toList();
        if (!unread.isEmpty()) {
            unread.forEach(n -> n.setRead(true));
            notificationRepository.saveAll(unread);
        }
        return ResponseEntity.ok(ApiResponse.success("Đã đánh dấu tất cả là đã đọc"));
    }

    private User requireCurrentUser(UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return userService.getByEmail(userDetails.getUsername());
    }
}
