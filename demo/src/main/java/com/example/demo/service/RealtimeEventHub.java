package com.example.demo.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.IOException;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

/**
 * Trung tâm phát sự kiện real-time qua Server-Sent Events (SSE) theo kênh:
 * {@code club:{clubId}}, {@code user:{userId}}, {@code group:{groupId}}.
 */
@Service
public class RealtimeEventHub {

    private static final Logger log = LoggerFactory.getLogger(RealtimeEventHub.class);
    private static final long EMITTER_TIMEOUT_MS = 0L; // Không tự ngắt; dùng heartbeat giữ kết nối.

    private final ConcurrentHashMap<String, CopyOnWriteArrayList<SseEmitter>> channels =
            new ConcurrentHashMap<>();

    public static String clubChannel(long clubId) {
        return "club:" + clubId;
    }

    public static String userChannel(long userId) {
        return "user:" + userId;
    }

    public static String groupChannel(long groupId) {
        return "group:" + groupId;
    }

    public SseEmitter subscribe(String channel) {
        SseEmitter emitter = new SseEmitter(EMITTER_TIMEOUT_MS);
        CopyOnWriteArrayList<SseEmitter> list =
                channels.computeIfAbsent(channel, key -> new CopyOnWriteArrayList<>());
        list.add(emitter);

        Runnable cleanup = () -> remove(channel, emitter);
        emitter.onCompletion(cleanup);
        emitter.onTimeout(cleanup);
        emitter.onError(ex -> cleanup.run());

        try {
            emitter.send(SseEmitter.event()
                    .comment(" ".repeat(2048))
                    .name("connected")
                    .data(Map.of("channel", channel)));
        } catch (IOException | IllegalStateException ex) {
            cleanup.run();
        }
        return emitter;
    }

    public void publish(String channel, String eventName, Object payload) {
        CopyOnWriteArrayList<SseEmitter> list = channels.get(channel);
        if (list == null || list.isEmpty()) {
            return;
        }
        for (SseEmitter emitter : List.copyOf(list)) {
            try {
                emitter.send(SseEmitter.event()
                        .name(eventName)
                        .data(payload));
            } catch (IOException | IllegalStateException ex) {
                remove(channel, emitter);
                log.debug("Da go bo SSE emitter ngat ket noi tren kenh {}", channel);
            }
        }
    }

    /**
     * Phát sự kiện sau khi transaction hiện tại commit; nếu không có transaction
     * đang mở thì phát ngay lập tức.
     */
    public void publishAfterCommit(String channel, String eventName, Object payload) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    publish(channel, eventName, payload);
                }
            });
        } else {
            publish(channel, eventName, payload);
        }
    }

    @Scheduled(fixedDelay = 25_000L)
    public void sendHeartbeat() {
        for (Map.Entry<String, CopyOnWriteArrayList<SseEmitter>> entry : channels.entrySet()) {
            String channel = entry.getKey();
            for (SseEmitter emitter : List.copyOf(entry.getValue())) {
                try {
                    emitter.send(SseEmitter.event().comment("ping"));
                } catch (IOException | IllegalStateException ex) {
                    remove(channel, emitter);
                }
            }
        }
    }

    public int subscriberCount(String channel) {
        CopyOnWriteArrayList<SseEmitter> list = channels.get(channel);
        return list == null ? 0 : list.size();
    }

    private void remove(String channel, SseEmitter emitter) {
        CopyOnWriteArrayList<SseEmitter> list = channels.get(channel);
        if (list != null) {
            list.remove(emitter);
            if (list.isEmpty()) {
                channels.remove(channel, list);
            }
        }
    }
}
