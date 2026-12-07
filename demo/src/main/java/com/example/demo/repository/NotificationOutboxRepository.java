package com.example.demo.repository;

import com.example.demo.entity.NotificationOutbox;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface NotificationOutboxRepository extends JpaRepository<NotificationOutbox, Long> {

    @Query("SELECT o FROM NotificationOutbox o "
            + "WHERE o.status = 'PENDING' AND o.nextRetryAt <= :now AND o.attempts < :maxAttempts "
            + "ORDER BY o.id ASC")
    List<NotificationOutbox> findDuePending(@Param("now") LocalDateTime now,
                                            @Param("maxAttempts") int maxAttempts);
}
