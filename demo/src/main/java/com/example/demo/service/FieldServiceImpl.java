package com.example.demo.service;

import com.example.demo.entity.FieldPrice;
import com.example.demo.repository.FieldRepository;
import com.example.demo.service.iservice.IFieldService;
import com.example.demo.utils.NativeQueryUtils;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.List;

@Service
public class FieldServiceImpl implements IFieldService {

    private final FieldRepository fieldRepository;

    public FieldServiceImpl(FieldRepository fieldRepository) {
        this.fieldRepository = fieldRepository;
    }

    @Override
    public List<FieldPrice> getPriceSanById(Long fieldId) {
        List<Object[]> rows = fieldRepository.getPriceSanById(fieldId);
        List<FieldPrice> prices = new ArrayList<>(rows.size());
        for (Object[] row : rows) {
            FieldPrice price = new FieldPrice();
            price.setNameField(NativeQueryUtils.asString(row, 0));
            price.setTimeRange(NativeQueryUtils.asString(row, 1));
            price.setPrice(NativeQueryUtils.asBigDecimal(row, 2));
            prices.add(price);
        }
        return prices;
    }
}
