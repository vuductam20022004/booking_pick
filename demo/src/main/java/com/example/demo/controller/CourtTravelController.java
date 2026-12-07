package com.example.demo.controller;

import com.example.demo.repository.SanRepository;
import com.example.demo.service.CourtTravelService;
import com.example.demo.service.CourtTravelService.AreaLocation;
import com.example.demo.service.CourtTravelService.Estimate;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class CourtTravelController {
    private final SanRepository courts;
    private final CourtTravelService travel;

    public CourtTravelController(SanRepository courts, CourtTravelService travel) {
        this.courts = courts;
        this.travel = travel;
    }

    @PostMapping("/api/sans/{clubId}/trip-estimate")
    public ResponseEntity<Estimate> trip(@PathVariable Long clubId, @Valid @RequestBody TripRequest request) {
        var club = courts.findById(clubId).orElse(null);
        if (club == null) return ResponseEntity.notFound().build();
        String vehicle = request.vehicle() == null ? "motorcycle" : request.vehicle();
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(
                travel.estimate(club, request.latitude(), request.longitude(), request.origin(), vehicle));
    }

    public record TripRequest(Double latitude, Double longitude, @Size(max = 160) String origin,
                              @Pattern(regexp = "car|motorcycle") String vehicle) {}

    @PostMapping("/api/sans/weather-location")
    public ResponseEntity<AreaLocation> weatherLocation(@Valid @RequestBody DistrictRequest request) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(travel.locateDistrict(request.district()));
    }

    public record DistrictRequest(@NotBlank @Size(max = 120) String district) {}
}
