package com.example.demo.entity;

import java.math.BigDecimal;

import jakarta.persistence.*;

@Entity
@Table(name = "timeSlot")

public class FieldPrice {

    @Id
    // @GeneratedValue(strategy = GenerationType.IDENTITY)

    @Column(name = "nameField")
    private String nameField;

    @Column(name = "timeRange")
    private String timeRange;
    
    @Column(name = "price")
    private BigDecimal price;



    // Getter, Setter
    public String getNameField() {
        return nameField;
    }
    public void setNameField(String nameField) {
        this.nameField = nameField;
    }

    
    public String getTimeRange() {
        return timeRange;
    }   
    public void setTimeRange(String timeRange) {
        this.timeRange = timeRange;
    }


    public BigDecimal getPrice() {
        return price;
    }
    public void setPrice(BigDecimal price) {
        this.price = price;
    }
    
}
