package com.example.demo.service;

import com.example.demo.repository.BookingDetailRepository;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class BookingReviewEligibilityTest {

    @Test
    void historyExposesEligibilityForEachBookingDetail() {
        BookingDetailRepository details = mock(BookingDetailRepository.class);
        Object[] paid = historyRow(11L, 1);
        Object[] unpaid = historyRow(12L, 0);
        when(details.findBookingDetailsByUserId(7L, "PAID")).thenReturn(List.of(paid, unpaid));

        var history = new BookingDetailServiceImpl(details).getBookingByUser(7L);

        assertThat(history).hasSize(2);
        assertThat(history.get(0).getBookingDetailId()).isEqualTo(11);
        assertThat(history.get(0).getBookingId()).isEqualTo(101);
        assertThat(history.get(0).isCanReview()).isTrue();
        assertThat(history.get(1).getBookingDetailId()).isEqualTo(12);
        assertThat(history.get(1).isCanReview()).isFalse();
    }

    private static Object[] historyRow(long detailId, int canReview) {
        Object[] row = new Object[17];
        row[4] = detailId;
        row[7] = 3L;
        row[15] = canReview;
        row[16] = 101L;
        return row;
    }
}
