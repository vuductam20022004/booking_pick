package com.example.demo.service;

import com.example.demo.entity.San;
import org.junit.jupiter.api.Test;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class CourtTravelServiceTest {
    private final FixtureMaps maps = new FixtureMaps();
    private final CourtTravelService travel = new CourtTravelService(maps);
    private final San court = new San();

    @Test
    void getsRoadDistanceAndDurationFromVietMap() {
        var origin = new CourtMapService.Point(21.0285, 105.8542);
        var destination = new CourtMapService.Point(21.0308, 105.7906);
        maps.courtLocation = new CourtMapService.Viewport(destination.lat(), destination.lng(), true);
        maps.route = new CourtMapService.RoadRoute(8236.6, 996303);

        var estimate = travel.estimate(court, origin.lat(), origin.lng(), null, "motorcycle");

        assertEquals("road", estimate.mode());
        assertEquals(8236.6, estimate.distanceMeters());
        assertEquals(996303.0, estimate.durationMillis());
        assertTrue(estimate.destinationApproximate());
        assertNull(maps.query);
        assertEquals(origin, maps.routeOrigin);
        assertEquals("motorcycle", maps.vehicle);
    }

    @Test
    void calculatesStraightLineIfNamedOriginResolvesButRoutingIsDown() {
        String query = "Bến xe Mỹ Đình, Hà Nội";
        var origin = new CourtMapService.Point(21.0285, 105.8542);
        maps.matches = List.of(new CourtMapService.PlaceMatch("origin", "Bến xe Mỹ Đình", query));
        maps.place = origin;
        maps.courtLocation = new CourtMapService.Viewport(21.0308, 105.7906, false);

        var estimate = travel.estimate(court, null, null, query, "car");

        assertEquals("straight_line", estimate.mode());
        assertEquals(6606, estimate.distanceMeters(), 30);
        assertNull(estimate.durationMillis());
        assertEquals(query, estimate.originLabel());
    }

    @Test
    void returnsCandidatesInsteadOfPickingAmongAmbiguousOrigins() {
        maps.matches = List.of(
                new CourtMapService.PlaceMatch("1", "Bến xe Mỹ Đình", "Bến xe Mỹ Đình, Hà Nội"),
                new CourtMapService.PlaceMatch("2", "Bến xe Giáp Bát", "Bến xe Giáp Bát, Hà Nội"));

        var estimate = travel.estimate(court, null, null, "Bến xe", "car");

        assertEquals("ambiguous_origin", estimate.status());
        assertEquals(2, estimate.suggestions().size());
        assertNull(estimate.distanceMeters());
        assertNull(maps.routeOrigin);
    }

    @Test
    void looksUpHanoiDistrictsInDistrictLayer() {
        maps.matches = List.of(new CourtMapService.PlaceMatch("district", "Quận Ba Đình", "Quận Ba Đình, Thành phố Hà Nội"));
        maps.place = new CourtMapService.Point(21.035, 105.829);

        var area = travel.locateDistrict("Ba Đình");

        assertEquals("ok", area.status());
        assertEquals(21.035, area.latitude());
        assertEquals(105.829, area.longitude());
        assertEquals("DIST", maps.layers);
        assertEquals("Quận Ba Đình, Hà Nội", maps.query);
    }

    private static final class FixtureMaps extends CourtMapService {
        List<PlaceMatch> matches = List.of();
        Point place;
        Viewport courtLocation;
        RoadRoute route;
        Point routeOrigin;
        String query;
        String layers;
        String vehicle;

        FixtureMaps() {
            super(RestClient.builder(), "", "");
        }

        @Override
        public Viewport location(San court) {
            return courtLocation;
        }

        @Override
        List<PlaceMatch> searchPlaces(String text, String layerFilter) {
            query = text;
            layers = layerFilter;
            return matches;
        }

        @Override
        Point placePoint(String ref) {
            return place;
        }

        @Override
        RoadRoute roadRoute(Point origin, Point destination, String vehicle) {
            routeOrigin = origin;
            this.vehicle = vehicle;
            return route;
        }
    }
}
