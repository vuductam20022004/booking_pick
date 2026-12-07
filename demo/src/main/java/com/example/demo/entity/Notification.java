package com.example.demo.entity;




//file nay tao moi de luu thong bao gui den user

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "notifications")
public class Notification {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String title;
    private String message;

    @Column(name = "is_read")
    private boolean isRead = false; // Mặc định là chưa đọc

    @Column(name = "created_at")
    private LocalDateTime createdAt = LocalDateTime.now();
    
    // Loại thông báo (BOOKING, SYSTEM...)
    private String type; 

    // ID tham chiếu (Ví dụ: ID của Booking)
    @Column(name = "related_id")
    private Long relatedId;

    @ManyToOne
    @JoinColumn(name = "user_id")
    private User user; // Thông báo này gửi cho ai

    // Constructor, Getter, Setter
    public Notification() {}

    public Notification(String title, String message, User user, String type, Long relatedId) {
        this.title = title;
        this.message = message;
        this.user = user;
        this.type = type;
        this.relatedId = relatedId;
        this.createdAt = LocalDateTime.now();
        this.isRead = false;
    }
    
    //render getters and setters
    public Long getId() {
        return id;
    }
    public void setId(Long id) {
        this.id = id;
    }
    public String getTitle() {
        return title;
    }
    public void setTitle(String title) {
        this.title = title;
    }
    public String getMessage() {
        return message;
    }
    public void setMessage(String message) {
        this.message = message;
    }
    public boolean isRead() {
        return isRead;
    }
    public void setRead(boolean isRead) {
        this.isRead = isRead;
    }
    public LocalDateTime getCreatedAt() {
        return createdAt;
    }
    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }
    public String getType() {
        return type;
    }
    public void setType(String type) {
        this.type = type;
    }
    public Long getRelatedId() {
        return relatedId;
    }
    public void setRelatedId(Long relatedId) {
        this.relatedId = relatedId;
    }
    public User getUser() {
        return user;
    }
    public void setUser(User user) {
        this.user = user;
    }
}
