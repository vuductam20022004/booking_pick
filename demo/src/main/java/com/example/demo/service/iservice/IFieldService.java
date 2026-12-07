package com.example.demo.service.iservice;

import com.example.demo.entity.FieldPrice;

import java.util.List;

/**
 * Nghiệp vụ bảng giá theo khung giờ của sân.
 */
public interface IFieldService {

    List<FieldPrice> getPriceSanById(Long fieldId);
}
