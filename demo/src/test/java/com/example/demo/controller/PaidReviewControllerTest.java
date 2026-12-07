package com.example.demo.controller;

import com.example.demo.entity.Review;
import com.example.demo.entity.User;
import com.example.demo.exception.GlobalExceptionHandler;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.ReviewRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.ReviewServiceImpl;
import com.example.demo.service.iservice.IUserService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.ArgumentCaptor;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.TestingAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.method.annotation.AuthenticationPrincipalArgumentResolver;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.util.List;
import java.util.Optional;

import static com.example.demo.common.PaymentStatus.PAID;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class PaidReviewControllerTest {

    private static final long CUSTOMER = 7L;
    private static final long COURT = 3L;
    private static final String EMAIL = "customer@example.test";
    private static final String REVIEW = """
            {"san_id": 3, "soSao": 5, "binhLuan": "Good court", "user_id": 99}
            """;

    private final BookingRepository bookings = mock(BookingRepository.class);
    private final ReviewRepository reviews = mock(ReviewRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final IUserService userService = mock(IUserService.class);
    private final User customer = new User(CUSTOMER, "Customer", null, EMAIL, null);

    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        ReviewServiceImpl service = new ReviewServiceImpl(reviews, bookings, users);
        mvc = MockMvcBuilders.standaloneSetup(new ReviewController(service, userService))
                .setCustomArgumentResolvers(new AuthenticationPrincipalArgumentResolver())
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @AfterEach
    void clearAuthentication() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void anonymousReviewIsRejected() throws Exception {
        mvc.perform(post("/api/reviews").contentType(MediaType.APPLICATION_JSON).content(REVIEW))
                .andExpect(status().isUnauthorized());
        verifyNoInteractions(bookings, users, reviews);
    }

    @Test
    void bookingWithoutPaidPaymentIsRejectedBeforeWriting() throws Exception {
        signIn();

        mvc.perform(post("/api/reviews").contentType(MediaType.APPLICATION_JSON).content(REVIEW))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.success").value(false));

        verify(bookings).existsBookingWithPaymentStatus(CUSTOMER, COURT, PAID);
        verifyNoInteractions(users, reviews);
    }

    @Test
    void paidCustomerCreatesReviewUsingPrincipal() throws Exception {
        allowPaidCustomer();

        mvc.perform(post("/api/reviews").contentType(MediaType.APPLICATION_JSON).content(REVIEW))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        ArgumentCaptor<Review> saved = ArgumentCaptor.forClass(Review.class);
        verify(reviews).save(saved.capture());
        assertThat(saved.getValue().getUserId()).isEqualTo(CUSTOMER);
        assertThat(saved.getValue().getSanId()).isEqualTo(COURT);
        assertThat(saved.getValue().getRating()).isEqualTo(5);
    }

    @Test
    void ratingAgainUpdatesExistingReview() throws Exception {
        allowPaidCustomer();
        Review existing = new Review();
        existing.setId(41L);
        existing.setRating(3);
        when(reviews.findBySanIdAndUserIdOrderByIdDesc(COURT, CUSTOMER)).thenReturn(List.of(existing));

        mvc.perform(post("/api/reviews").contentType(MediaType.APPLICATION_JSON).content(REVIEW))
                .andExpect(status().isOk());

        verify(reviews).save(existing);
        assertThat(existing.getId()).isEqualTo(41);
        assertThat(existing.getRating()).isEqualTo(5);
        assertThat(existing.getComment()).isEqualTo("Good court");
    }

    @ParameterizedTest
    @ValueSource(strings = {"0", "6", "4.9", "null"})
    void invalidStarsAreRejectedBeforeCheckingEligibility(String stars) throws Exception {
        signIn();
        String body = "{\"san_id\": 3, \"soSao\": " + stars + "}";
        mvc.perform(post("/api/reviews").contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isBadRequest());
        verifyNoInteractions(bookings, users, reviews);
    }

    private void signIn() {
        var principal = org.springframework.security.core.userdetails.User.withUsername(EMAIL)
                .password("unused")
                .roles("USER")
                .build();
        SecurityContextHolder.getContext().setAuthentication(
                new TestingAuthenticationToken(principal, null, "ROLE_USER"));
        when(userService.getByEmail(EMAIL)).thenReturn(customer);
    }

    private void allowPaidCustomer() {
        signIn();
        when(bookings.existsBookingWithPaymentStatus(CUSTOMER, COURT, PAID)).thenReturn(true);
        when(users.findByIdForUpdate(CUSTOMER)).thenReturn(Optional.of(customer));
    }
}
