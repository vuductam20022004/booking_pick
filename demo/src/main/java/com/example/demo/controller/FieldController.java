package com.example.demo.controller;

import com.example.demo.entity.FieldPrice;
import com.example.demo.service.iservice.IFieldService;
import org.springframework.web.bind.annotation.CrossOrigin;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Bảng giá theo khung giờ của sân.
 */
@CrossOrigin(origins = "*")
@RestController
@RequestMapping("/api/fields")
public class FieldController {

    private final IFieldService fieldService;

    public FieldController(IFieldService fieldService) {
        this.fieldService = fieldService;
    }

    /** GET /api/fields/{fieldId}/prices */
    @GetMapping("/{fieldId}/prices")
    public List<FieldPrice> getPriceSanById(@PathVariable Long fieldId) {
        return fieldService.getPriceSanById(fieldId);
    }
}
