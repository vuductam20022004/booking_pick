package com.example.demo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;

@Embeddable
@Getter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
@AllArgsConstructor
public class BookedAddon {
    @Column(name = "service_id", nullable = false)
    private long serviceId;
    @Column(nullable = false)
    private String name;
    @Column(nullable = false)
    private String unit;
    @Column(name = "unit_price", nullable = false)
    private int unitPrice;
    @Column(nullable = false)
    private int quantity;

    public long getLineTotal() {
        return (long) unitPrice * quantity;
    }
}
