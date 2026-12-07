package com.example.demo.service;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.ChuSanRepository;
import com.example.demo.security.JwtTokenProvider;
import com.example.demo.security.OwnerPrincipal;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;

class OwnerPortalTest {

    @Test
    void ownerJwtCarriesRoleOwnerAndOwnerIdDistinctFromUserJwt() {
        String secret = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
        JwtTokenProvider provider = new JwtTokenProvider(secret, 3_600_000L);

        String ownerToken = provider.generateOwnerToken(10007L, "owner@demo.datsan.test");
        assertTrue(provider.validateToken(ownerToken));
        assertEquals("owner@demo.datsan.test", provider.extractUsername(ownerToken));
        assertEquals(JwtTokenProvider.ROLE_OWNER, provider.extractRole(ownerToken));
        assertEquals(10007L, provider.extractOwnerId(ownerToken));

        String userToken = provider.generateToken("user@demo.datsan.test");
        assertTrue(provider.validateToken(userToken));
        assertNull(provider.extractRole(userToken));
        assertNull(provider.extractOwnerId(userToken));

        OwnerPrincipal principal = new OwnerPrincipal(10007L, "owner@demo.datsan.test");
        assertTrue(principal.authorities().stream()
                .anyMatch(a -> "ROLE_OWNER".equals(a.getAuthority())));
    }

    @Test
    void ownerServiceBlocksAccessToUnownedClub() {
        JdbcTemplate jdbc = stubCountJdbc(0);
        OwnerPortalService service = new OwnerPortalService(jdbc, mock(ChuSanRepository.class));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> service.getClubPricing(10007L, 999L));
        assertEquals(ErrorCode.FORBIDDEN, ex.getErrorCode());
    }

    @Test
    void ownerServiceValidatesTimeRangeAndAddonCategory() {
        JdbcTemplate jdbc = stubCountJdbc(1);
        OwnerPortalService service = new OwnerPortalService(jdbc, mock(ChuSanRepository.class));

        BusinessException badRange = assertThrows(BusinessException.class,
                () -> service.addTimeSlot(1L, 10L,
                        new OwnerPortalService.TimeSlotPayload(5L, "invalid-range", 100_000L)));
        assertEquals(ErrorCode.BAD_REQUEST, badRange.getErrorCode());

        BusinessException badCategory = assertThrows(BusinessException.class,
                () -> service.createAddon(1L, 10L,
                        new OwnerPortalService.AddonPayload("Nước", "UNKNOWN", "chai", 15000, true)));
        assertEquals(ErrorCode.BAD_REQUEST, badCategory.getErrorCode());
    }

    @Test
    void ownerServiceCheckInAndCancelIncludeAuditColumnsAndPublishSse() {
        List<String> executedSql = new ArrayList<>();
        JdbcTemplate jdbc = new JdbcTemplate() {
            @Override
            public <T> List<T> query(String sql, RowMapper<T> rowMapper, Object... args) {
                executedSql.add(sql);
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("id", 77L);
                row.put("clubId", 12L);
                row.put("clubName", "ACE Club");
                row.put("bookingDate", "2026-12-20");
                row.put("checkedIn", false);
                row.put("checkedInAt", null);
                row.put("ownerNote", null);
                row.put("bookingStatus", "CONFIRMED");
                @SuppressWarnings("unchecked")
                T mapped = (T) row;
                return List.of(mapped);
            }

            @Override
            public int update(String sql, Object... args) {
                executedSql.add(sql);
                return 1;
            }
        };

        RealtimeEventHub hub = new RealtimeEventHub();
        SseEmitter emitter = hub.subscribe(RealtimeEventHub.clubChannel(12L));
        OwnerPortalService service = new OwnerPortalService(jdbc, mock(ChuSanRepository.class), hub);

        Map<String, Object> checkedIn = service.checkInBooking(1L, 77L);
        assertEquals(true, checkedIn.get("checkedIn"));
        assertTrue(executedSql.stream().anyMatch(s -> s.contains("checked_in_at") && s.contains("owner_note")));

        Map<String, Object> cancelled = service.cancelBooking(1L, 77L);
        assertEquals("CANCELLED", cancelled.get("bookingStatus"));
        assertTrue(executedSql.stream().anyMatch(s -> s.contains("booking_status = 'CANCELLED'")));
        assertEquals(1, hub.subscriberCount(RealtimeEventHub.clubChannel(12L)));
        emitter.complete();
    }

    private static JdbcTemplate stubCountJdbc(int count) {
        return new JdbcTemplate() {
            @Override
            @SuppressWarnings("unchecked")
            public <T> T queryForObject(String sql, Class<T> requiredType, Object... args) {
                if (requiredType == Integer.class) {
                    return (T) Integer.valueOf(count);
                }
                return null;
            }
        };
    }
}
