package com.example.demo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * Đánh giá sân (bảng danhGia).
 */
@Entity
@Table(name = "danhGia")
public class Review {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "san_id")
    private Long sanId;

    @Column(name = "user_id")
    private Long userId;

    @Column(name = "binhLuan")
    private String comment;

    @Column(name = "soSao")
    private double rating;

    @Column(name = "created_at")
    private LocalDateTime ngayTao;

    /**
     * Quan hệ chỉ-đọc tới User (để JPQL lấy fullName, avtUser).
     * insertable/updatable = false nên set đối tượng này KHÔNG ghi được user_id,
     * khi tạo mới phải set {@link #userId}.
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", referencedColumnName = "id", insertable = false, updatable = false)
    private User user;

    /**
     * Quan hệ chỉ-đọc tới San. Xem ghi chú ở {@link #user}: khi tạo mới
     * phải set {@link #sanId}.
     */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "san_id", referencedColumnName = "id", insertable = false, updatable = false)
    private San san;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getSanId() {
        return sanId;
    }

    public void setSanId(Long sanId) {
        this.sanId = sanId;
    }

    public Long getUserId() {
        return userId;
    }

    public void setUserId(Long userId) {
        this.userId = userId;
    }

    public String getComment() {
        return comment;
    }

    public void setComment(String comment) {
        this.comment = comment;
    }

    public double getRating() {
        return rating;
    }

    public void setRating(double rating) {
        this.rating = rating;
    }

    public LocalDateTime getNgayTao() {
        return ngayTao;
    }

    public void setNgayTao(LocalDateTime ngayTao) {
        this.ngayTao = ngayTao;
    }

    public User getUser() {
        return user;
    }

    public void setUser(User user) {
        this.user = user;
    }

    public San getSan() {
        return san;
    }

    public void setSan(San san) {
        this.san = san;
    }
}
