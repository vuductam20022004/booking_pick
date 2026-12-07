package com.example.demo.repository;

import com.example.demo.entity.Notification;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface NotificationRepository extends JpaRepository<Notification, Long> {

    /** Thông báo của một user, mới nhất lên đầu (UserId -> user.id). */
    List<Notification> findByUserIdOrderByCreatedAtDesc(Long userId);
}
