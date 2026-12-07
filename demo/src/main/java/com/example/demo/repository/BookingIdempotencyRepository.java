package com.example.demo.repository;

import com.example.demo.entity.BookingIdempotency;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface BookingIdempotencyRepository extends JpaRepository<BookingIdempotency, String> {

    Optional<BookingIdempotency> findByIdempotencyKey(String idempotencyKey);
}
