package com.example.demo.controller;

import com.example.demo.repository.CourtAddonRepository;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
public class CourtAddonController {
    private final CourtAddonRepository addons;

    public CourtAddonController(CourtAddonRepository addons) {
        this.addons = addons;
    }

    @GetMapping("/api/sans/{clubId}/services")
    public List<MenuItem> getMenu(@PathVariable Long clubId) {
        return addons.findByClubIdAndActiveTrueOrderByCategoryAscNameAsc(clubId).stream()
                .map(item -> new MenuItem(item.getId(), item.getName(), item.getCategory(),
                        item.getUnit(), item.getUnitPrice()))
                .toList();
    }

    public record MenuItem(Long id, String name, String category, String unit, int unitPrice) {}
}
