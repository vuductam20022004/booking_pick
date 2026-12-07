package com.example.demo.dto.request;

import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonProperty;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

import java.math.BigDecimal;

public record AddonSelection(
        @NotNull @Positive Long serviceId,
        @NotNull @Min(1) @Max(20) Integer quantity
) {
    @JsonCreator
    public static AddonSelection fromJson(@JsonProperty("serviceId") BigDecimal serviceId,
                                          @JsonProperty("quantity") BigDecimal quantity) {
        return new AddonSelection(serviceId == null ? null : serviceId.longValueExact(),
                quantity == null ? null : quantity.intValueExact());
    }
}
