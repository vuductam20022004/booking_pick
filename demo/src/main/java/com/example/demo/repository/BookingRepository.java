package com.example.demo.repository;

import com.example.demo.common.PaymentStatus;
import com.example.demo.entity.Booking;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@Repository
public interface BookingRepository extends JpaRepository<Booking, Long> {

    Optional<Booking> findByIdAndUserId(Long id, Long userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM Booking b WHERE b.id = :id")
    Optional<Booking> lockById(@Param("id") Long id);

    @Query("""
            SELECT b FROM Booking b
            WHERE b.status = 'PENDING_PAYMENT'
              AND b.expiresAt IS NOT NULL
              AND b.expiresAt <= :now
            """)
    List<Booking> findExpiredPendingBookings(@Param("now") LocalDateTime now);

    @Query("""
            SELECT CASE WHEN COUNT(b) > 0 THEN true ELSE false END
            FROM Booking b
            WHERE b.userId = :userId AND b.clubId = :clubId
              AND EXISTS (
                  SELECT 1 FROM PaymentTransaction p
                  WHERE p.bookingId = b.id AND p.status = :status
              )
            """)
    boolean existsBookingWithPaymentStatus(@Param("userId") Long userId,
                                           @Param("clubId") Long clubId,
                                           @Param("status") PaymentStatus status);
}
