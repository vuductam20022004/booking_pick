package com.example.demo.dto.response;

import com.example.demo.entity.Notification;

import java.time.LocalDateTime;

/**
 * DTO thông báo trả về cho client, không kèm entity User.
 */
public record NotificationResponse(
        Long id,
        String title,
        String message,
        boolean read,
        String type,
        Long relatedId,
        LocalDateTime createdAt
) {
    public static NotificationResponse from(Notification entity) {
        return new NotificationResponse(
                entity.getId(),
                entity.getTitle(),
                entity.getMessage(),
                entity.isRead(),
                entity.getType(),
                entity.getRelatedId(),
                entity.getCreatedAt()
        );
    }
}
