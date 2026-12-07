package com.example.demo.service;

import com.example.demo.dto.request.AddonSelection;
import com.example.demo.dto.request.BookingDetailRequest;
import com.example.demo.dto.request.BookingRequest;
import com.example.demo.entity.Booking;
import com.example.demo.entity.CourtAddon;
import com.example.demo.entity.User;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.BookingIdempotencyRepository;
import com.example.demo.repository.BookingDetailRepository;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.CourtAddonRepository;
import com.example.demo.repository.FieldRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.repository.SanRepository;
import com.example.demo.entity.San;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.BeanUtils;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.test.util.ReflectionTestUtils;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Optional;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

class CourtAddonBookingTest {
    private static final long CLUB = 3L;
    private static final long CUSTOMER = 7L;
    private static final long WATER = 21L;
    private static final LocalDate DATE = LocalDate.of(2027, 3, 1);

    private final FieldRepository fields = mock(FieldRepository.class);
    private final CourtAddonRepository addons = mock(CourtAddonRepository.class);
    private final BookingRepository bookings = mock(BookingRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final PricingServiceImpl pricing = new PricingServiceImpl(fields, addons);
    private final SanRepository courts = mock(SanRepository.class);
    private final BookingServiceImpl service = new BookingServiceImpl(bookings,
            mock(BookingIdempotencyRepository.class), mock(ApplicationEventPublisher.class), pricing, users,
            new BookingSchedule(courts, mock(BookingDetailRepository.class)));

    @Test
    void quoteAndSavedOrderUseCatalogPriceAndPreserveSlotPrice() {
        configureCourtPrice();
        configureWater(12_000);
        BookingRequest request = request(new AddonSelection(WATER, 2));
        request.setExpectedTotalPrice(124_000L);
        request.setTotalPrice(1);
        when(users.findByIdForUpdate(CUSTOMER)).thenReturn(Optional.of(new User()));
        when(courts.findByIdForBooking(CLUB)).thenReturn(Optional.of(new San()));
        when(bookings.save(any())).thenAnswer(call -> call.getArgument(0));

        var quote = pricing.quote(CLUB, DATE, request.getDetails(), request.getServices());
        assertThat(quote.getCourtTotal()).isEqualTo(100_000);
        assertThat(quote.getServiceTotal()).isEqualTo(24_000);
        assertThat(quote.getTotalPrice()).isEqualTo(124_000);
        Booking saved = service.createBooking(request, CUSTOMER, "checkout-1");
        assertThat(saved.getTotalPrice()).isEqualTo(124_000);
        assertThat(saved.getDetails().getFirst().getPrice()).isEqualTo(100_000);
        assertThat(saved.getServices()).singleElement().satisfies(addon -> {
            assertThat(addon.getName()).isEqualTo("Nước suối");
            assertThat(addon.getUnitPrice()).isEqualTo(12_000);
            assertThat(addon.getLineTotal()).isEqualTo(24_000);
        });
    }

    @Test
    void staleQuoteIsRejectedBeforeCreatingOrder() {
        configureCourtPrice();
        configureWater(13_000);
        BookingRequest request = request(new AddonSelection(WATER, 2));
        request.setExpectedTotalPrice(124_000L);

        assertThatThrownBy(() -> service.createBooking(request, CUSTOMER, null))
                .isInstanceOfSatisfying(BusinessException.class,
                        error -> assertThat(error.getErrorCode()).isEqualTo(ErrorCode.BOOKING_PRICE_CHANGED));
        verifyNoInteractions(bookings);
    }

    @Test
    void missingAndDuplicateCatalogItemsAreRejected() {
        configureCourtPrice();
        BookingRequest request = request(new AddonSelection(WATER, 1));
        assertThatThrownBy(() -> pricing.quote(CLUB, DATE, request.getDetails(), request.getServices()))
                .isInstanceOfSatisfying(BusinessException.class,
                        error -> assertThat(error.getErrorCode()).isEqualTo(ErrorCode.BOOKING_SERVICE_UNAVAILABLE));
        assertThatThrownBy(() -> pricing.quote(CLUB, DATE, request.getDetails(),
                List.of(new AddonSelection(WATER, 1), new AddonSelection(WATER, 1))))
                .isInstanceOfSatisfying(BusinessException.class,
                        error -> assertThat(error.getErrorCode()).isEqualTo(ErrorCode.BAD_REQUEST));
    }

    @Test
    void legacySlotOnlyQuoteNeverQueriesCatalog() {
        configureCourtPrice();

        var quote = pricing.quote(CLUB, DATE, request().getDetails(), null);
        assertThat(quote.getTotalPrice()).isEqualTo(100_000);
        assertThat(quote.getServiceTotal()).isZero();
        assertThat(quote.getServices()).isEmpty();
        verifyNoInteractions(addons);
    }

    @Test
    void fractionalQuantityIsNotTruncated() {
        var mapper = new ObjectMapper();
        assertThatThrownBy(() -> mapper.readValue(
                "{\"serviceId\":21,\"quantity\":1.5}", AddonSelection.class))
                .hasRootCauseInstanceOf(ArithmeticException.class);
    }

    private BookingRequest request(AddonSelection... selections) {
        var detail = new BookingDetailRequest();
        detail.setFieldId("A1");
        detail.setTimeStart(LocalTime.of(9, 0));
        detail.setTimeEnd(LocalTime.of(9, 30));
        var request = new BookingRequest();
        request.setClubId(CLUB);
        request.setBookingDate(DATE);
        request.setDetails(List.of(detail));
        request.setServices(List.of(selections));
        return request;
    }

    private void configureCourtPrice() {
        when(fields.getPriceSanById(CLUB)).thenReturn(
                List.<Object[]>of(new Object[]{"A1", "08:00-10:00", BigDecimal.valueOf(100_000)}));
    }

    private void configureWater(int price) {
        CourtAddon water = BeanUtils.instantiateClass(CourtAddon.class);
        ReflectionTestUtils.setField(water, "id", WATER);
        ReflectionTestUtils.setField(water, "name", "Nước suối");
        ReflectionTestUtils.setField(water, "unit", "chai");
        ReflectionTestUtils.setField(water, "unitPrice", price);
        when(addons.findByClubIdAndActiveTrueAndIdIn(CLUB, Set.of(WATER))).thenReturn(List.of(water));
    }
}
