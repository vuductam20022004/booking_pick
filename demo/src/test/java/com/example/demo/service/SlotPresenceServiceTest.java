package com.example.demo.service;

import com.example.demo.service.SlotPresenceService.HoldView;
import com.example.demo.service.SlotPresenceService.LockResult;
import com.example.demo.service.SlotPresenceService.SelectResult;
import com.example.demo.service.SlotPresenceService.SlotRef;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class SlotPresenceServiceTest {

    private static final class MutableClock extends Clock {
        private Instant current;

        MutableClock(Instant initial) {
            this.current = initial;
        }

        void advanceSeconds(long seconds) {
            this.current = this.current.plusSeconds(seconds);
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return current;
        }
    }

    private static final class RecordingHub extends RealtimeEventHub {
        final AtomicInteger presenceEvents = new AtomicInteger();

        @Override
        public void publish(String channel, String eventName, Object payload) {
            if ("slot_presence".equals(eventName)) {
                presenceEvents.incrementAndGet();
            }
        }
    }

    @Test
    void selectingSlotPreventsAnotherClientFromSelectingSameSlot() {
        RecordingHub hub = new RecordingHub();
        MutableClock clock = new MutableClock(Instant.parse("2026-12-08T01:00:00Z"));
        SlotPresenceService service = new SlotPresenceService(hub, null, clock);

        SelectResult aSelect = service.updateSelection(
                1L, "2026-12-09", "client-a", List.of(new SlotRef("a1", "8:00")));

        assertTrue(aSelect.conflicts().isEmpty());
        assertEquals(1, aSelect.holds().size());
        HoldView hold = aSelect.holds().get(0);
        assertEquals("A1", hold.fieldId());
        assertEquals("08:00", hold.timeStart());
        assertEquals("SELECTING", hold.state());
        assertEquals("client-a", hold.clientId());
        assertEquals(1, hub.presenceEvents.get());

        // Client B cố gắng chọn cùng slot A1 08:00 -> bị từ chối và báo conflict.
        SelectResult bSelect = service.updateSelection(
                1L, "2026-12-09", "client-b", List.of(new SlotRef("A1", "08:00")));

        assertEquals(1, bSelect.conflicts().size());
        assertEquals("A1", bSelect.conflicts().get(0).fieldId());
        assertEquals("08:00", bSelect.conflicts().get(0).timeStart());
        assertEquals(1, bSelect.holds().size());
        assertEquals("client-a", bSelect.holds().get(0).clientId());
    }

    @Test
    void lockSlotsUpgradesToTenMinutesAndBlocksOtherClient() {
        RecordingHub hub = new RecordingHub();
        Instant start = Instant.parse("2026-12-08T01:00:00Z");
        MutableClock clock = new MutableClock(start);
        SlotPresenceService service = new SlotPresenceService(hub, null, clock);

        service.updateSelection(1L, "2026-12-09", "client-a",
                List.of(new SlotRef("A1", "08:00"), new SlotRef("A1", "08:30")));

        LockResult lock = service.lockSlots(1L, "2026-12-09", "client-a",
                List.of(new SlotRef("A1", "08:00"), new SlotRef("A1", "08:30")));

        assertTrue(lock.success());
        assertEquals(start.plusSeconds(600).toString(), lock.expiresAt());
        assertEquals(2, lock.holds().size());
        assertTrue(lock.holds().stream().allMatch(h -> "LOCKED".equals(h.state())));

        // Client B thử khóa hoặc chọn cùng slot -> bị từ chối.
        LockResult bLock = service.lockSlots(1L, "2026-12-09", "client-b",
                List.of(new SlotRef("A1", "08:30")));
        assertFalse(bLock.success());
        assertEquals(1, bLock.conflicts().size());
    }

    @Test
    void expiredSelectingAndLockedHoldsArePurgedAutomatically() {
        RecordingHub hub = new RecordingHub();
        MutableClock clock = new MutableClock(Instant.parse("2026-12-08T01:00:00Z"));
        SlotPresenceService service = new SlotPresenceService(hub, null, clock);

        service.updateSelection(1L, "2026-12-09", "client-a", List.of(new SlotRef("A1", "09:00")));
        clock.advanceSeconds(61);
        service.purgeExpiredHolds();
        assertTrue(service.snapshot(1L, "2026-12-09").isEmpty());

        LockResult locked = service.lockSlots(1L, "2026-12-09", "client-b",
                List.of(new SlotRef("A1", "09:00")));
        assertTrue(locked.success());
        clock.advanceSeconds(599);
        service.purgeExpiredHolds();
        assertEquals(1, service.snapshot(1L, "2026-12-09").size());

        clock.advanceSeconds(2);
        service.purgeExpiredHolds();
        assertTrue(service.snapshot(1L, "2026-12-09").isEmpty());
    }

    @Test
    void releaseClientHoldsRespectsIncludeLockedFlag() {
        RecordingHub hub = new RecordingHub();
        MutableClock clock = new MutableClock(Instant.parse("2026-12-08T01:00:00Z"));
        SlotPresenceService service = new SlotPresenceService(hub, null, clock);

        service.lockSlots(1L, "2026-12-09", "client-a", List.of(new SlotRef("A1", "10:00")));

        // includeLocked=false giữ nguyên LOCKED
        List<HoldView> afterSoftRelease = service.releaseClientHolds(1L, "2026-12-09", "client-a", false);
        assertEquals(1, afterSoftRelease.size());
        assertEquals("LOCKED", afterSoftRelease.get(0).state());

        // includeLocked=true giải phóng hoàn toàn
        List<HoldView> afterFullRelease = service.releaseClientHolds(1L, "2026-12-09", "client-a", true);
        assertTrue(afterFullRelease.isEmpty());
    }
}
