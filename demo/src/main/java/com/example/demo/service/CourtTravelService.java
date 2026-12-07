package com.example.demo.service;

import com.example.demo.entity.San;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.CourtMapService.PlaceMatch;
import com.example.demo.service.CourtMapService.Point;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClientException;

import java.util.List;

@Service
public class CourtTravelService {
    private static final double EARTH_RADIUS_METERS = 6_371_000;
    private final CourtMapService maps;

    public CourtTravelService(CourtMapService maps) {
        this.maps = maps;
    }

    public Estimate estimate(San court, Double latitude, Double longitude, String place, String vehicle) {
        String query = place == null ? "" : place.strip();
        Point origin = CourtMapService.validPoint(latitude, longitude);
        if (query.isBlank() ? origin == null : latitude != null || longitude != null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST);
        }
        String label = "GPS của bạn";
        if (!query.isBlank()) {
            String normalized = CourtMapService.normalize(query);
            boolean district = normalized.startsWith("quan ") || normalized.startsWith("huyen ");
            var result = locate(query, district ? "DIST" : null, false);
            if (result.point() == null) {
                return new Estimate(result.status(), null, null, null, null, false, result.suggestions());
            }
            origin = result.point();
            label = district ? "khu vực " + result.label() : result.label();
        }
        var courtLocation = maps.location(court);
        if (courtLocation == null) return Estimate.unavailable("court_location_missing");
        var destination = new Point(courtLocation.latitude(), courtLocation.longitude());
        var route = maps.roadRoute(origin, destination, vehicle);
        if (route != null && (route.meters() > 0 || origin.equals(destination))) {
            return new Estimate("ok", "road", route.meters(), route.millis(), label,
                    courtLocation.approximate(), List.of());
        }
        return new Estimate("ok", "straight_line", straightLineMeters(origin, destination), null, label,
                courtLocation.approximate(), List.of());
    }

    public AreaLocation locateDistrict(String district) {
        String query = district.strip();
        String normal = CourtMapService.normalize(query);
        if (!normal.contains("ha noi")) query += ", Hà Nội";
        PlaceResolution result;
        if (normal.startsWith("quan ") || normal.startsWith("huyen ") || normal.startsWith("thi xa ")) {
            result = locate(query, "DIST", true);
        } else {
            result = locate("Quận " + query, "DIST", true);
            if (result.status().equals("origin_not_found")) result = locate("Huyện " + query, "DIST", true);
        }
        Point point = result.point();
        return new AreaLocation(result.status(), result.label(), point == null ? null : point.lat(),
                point == null ? null : point.lng(), result.suggestions());
    }

    private PlaceResolution locate(String query, String layers, boolean hanoiOnly) {
        try {
            var matches = maps.searchPlaces(query, layers).stream().distinct().toList();
            if (hanoiOnly) {
                matches = matches.stream().filter(hit -> CourtMapService.normalize(hit.display()).endsWith("ha noi")).toList();
            }
            if (matches.isEmpty()) return new PlaceResolution("origin_not_found", null, null, List.of());
            var exact = matches.stream().filter(hit -> matches(query, hit)).toList();
            var choices = exact.isEmpty() ? matches : exact;
            if (choices.size() != 1) {
                return new PlaceResolution("ambiguous_origin", null, null,
                        choices.stream().map(PlaceMatch::display).distinct().limit(3).toList());
            }
            var match = choices.getFirst();
            var point = maps.placePoint(match.ref());
            return new PlaceResolution(point == null ? "origin_not_found" : "ok", point, match.display(), List.of());
        } catch (RestClientException ignored) {
            return new PlaceResolution("unavailable", null, null, List.of());
        }
    }

    private static boolean matches(String query, PlaceMatch hit) {
        String display = CourtMapService.normalize(hit.display());
        String normalized = CourtMapService.normalize(query);
        String name = CourtMapService.normalize(hit.name());
        if (normalized.equals(display) || normalized.equals(name)) return true;
        int comma = normalized.indexOf(',');
        return comma > 0 && normalized.substring(0, comma).equals(name)
                && display.endsWith(normalized.substring(comma + 1));
    }

    private static double straightLineMeters(Point from, Point to) {
        double dLat = Math.toRadians(to.lat() - from.lat());
        double dLng = Math.toRadians(to.lng() - from.lng());
        double sinLat = Math.sin(dLat / 2);
        double sinLng = Math.sin(dLng / 2);
        double a = sinLat * sinLat + Math.cos(Math.toRadians(from.lat())) * Math.cos(Math.toRadians(to.lat()))
                * sinLng * sinLng;
        return 2 * EARTH_RADIUS_METERS * Math.asin(Math.sqrt(Math.min(1, a)));
    }

    public record Estimate(String status, String mode, Double distanceMeters, Double durationMillis,
                           String originLabel, boolean destinationApproximate, List<String> suggestions) {
        static Estimate unavailable(String status) {
            return new Estimate(status, null, null, null, null, false, List.of());
        }
    }

    public record AreaLocation(String status, String label, Double latitude, Double longitude,
                               List<String> suggestions) {}

    private record PlaceResolution(String status, Point point, String label, List<String> suggestions) {}
}
