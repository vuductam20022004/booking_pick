package com.example.demo.service;

import com.example.demo.entity.San;
import com.fasterxml.jackson.databind.JsonNode;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.client.ClientHttpResponse;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.io.IOException;
import java.net.http.HttpClient;
import java.text.Normalizer;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.ArrayList;

@Service
public class CourtMapService {
    private static final Duration CACHE_AGE = Duration.ofHours(3);
    private static final Duration APPROXIMATE_CACHE_AGE = Duration.ofMinutes(15);
    private static final int MAX_IMAGES = 64;
    private static final int MAX_TILES = 128;
    private static final int MAX_IMAGE_BYTES = 512 * 1024;
    private static final int MIN_TILE_ZOOM = 11;
    private static final int MAX_TILE_ZOOM = 19;
    private static final double TILE_MARGIN_DEGREES = 0.6;

    private final RestClient vietmap;
    private final String tileKey;
    private final String searchKey;
    private final LinkedHashMap<MapKey, Cached<byte[]>> images = new LinkedHashMap<>(16, .75f, true);
    private final LinkedHashMap<MapKey, Cached<Viewport>> positions = new LinkedHashMap<>(16, .75f, true);
    private final LinkedHashMap<TileKey, Cached<Tile>> tiles = new LinkedHashMap<>(16, .75f, true);

    public CourtMapService(RestClient.Builder builder,
                           @Value("${vietmap.tile-key:}") String tileKey,
                           @Value("${vietmap.search-key:}") String searchKey) {
        var http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
        var requests = new JdkClientHttpRequestFactory(http);
        requests.setReadTimeout(Duration.ofSeconds(4));
        this.vietmap = builder.baseUrl("https://maps.vietmap.vn").requestFactory(requests).build();
        this.tileKey = tileKey;
        this.searchKey = searchKey;
    }

    public byte[] preview(San court) {
        if (tileKey.isBlank()) return null;
        MapKey key = mapKey(court);
        var cached = cached(images, key);
        if (cached != null) return cached.value();
        Viewport view = resolveViewport(key);
        if (view == null) return null;

        var form = new LinkedMultiValueMap<String, Object>();
        form.add("apikey", tileKey);
        form.add("lat", Double.toString(view.latitude()));
        form.add("lng", Double.toString(view.longitude()));
        form.add("zoom", view.approximate() ? "13" : "17");
        form.add("size", "600x320");
        var labelHeaders = new HttpHeaders();
        labelHeaders.setContentType(new MediaType("text", "plain", java.nio.charset.StandardCharsets.UTF_8));
        form.add("address", new HttpEntity<>(view.approximate() ? "Khu vực tham khảo" : key.address(), labelHeaders));
        try {
            byte[] png = vietmap.post().uri("/api/maps/statics/tm")
                    .contentType(MediaType.MULTIPART_FORM_DATA).body(form)
                    .exchange((request, response) -> readImage(response));
            if (MediaType.IMAGE_PNG.equals(imageType(png))) {
                remember(images, key, png, view.approximate() ? APPROXIMATE_CACHE_AGE : CACHE_AGE, MAX_IMAGES);
                return png;
            }
        } catch (RestClientException ignored) {
            // Provider errors may contain request credentials. Keep the address usable on the client.
        }
        return null;
    }

    public Viewport viewport(San court) {
        return tileKey.isBlank() ? null : location(court);
    }

    public Viewport location(San court) {
        return resolveViewport(mapKey(court));
    }

    List<PlaceMatch> searchPlaces(String text, String layers) {
        if (searchKey.isBlank()) throw new RestClientException("VietMap search is unavailable");
        JsonNode results = vietmap.get()
                .uri(builder -> {
                    var uri = builder.path("/api/autocomplete/v4").queryParam("apikey", "{key}")
                            .queryParam("text", "{text}").queryParam("display_type", 2);
                    if (layers != null) uri.queryParam("layers", layers);
                    return uri.build(searchKey, text);
                })
                .retrieve().body(JsonNode.class);
        if (results == null || !results.isArray()) throw new RestClientException("Invalid place search response");
        var matches = new ArrayList<PlaceMatch>();
        for (JsonNode row : results) {
            String ref = row.path("ref_id").asText();
            String display = row.path("display").asText();
            if (!ref.isBlank() && !display.isBlank()) {
                matches.add(new PlaceMatch(ref, row.path("name").asText(), display));
            }
        }
        return matches;
    }

    Point placePoint(String ref) {
        JsonNode place = lookupPlace(ref);
        return place == null ? null : validPoint(place.path("lat").asDouble(Double.NaN),
                place.path("lng").asDouble(Double.NaN));
    }

    RoadRoute roadRoute(Point origin, Point destination, String vehicle) {
        if (searchKey.isBlank()) return null;
        try {
            JsonNode result = vietmap.get()
                    .uri("/api/route/v4?apikey={key}&point={from}&point={to}&vehicle={vehicle}",
                            searchKey, origin.lat() + "," + origin.lng(),
                            destination.lat() + "," + destination.lng(), vehicle)
                    .retrieve().body(JsonNode.class);
            if (result == null || !"OK".equals(result.path("code").asText())) return null;
            JsonNode route = result.path("paths").path(0);
            double meters = route.path("distance").asDouble(Double.NaN);
            double millis = route.path("time").asDouble(Double.NaN);
            if (!Double.isFinite(meters) || !Double.isFinite(millis) || meters < 0 || millis < 0) return null;
            return new RoadRoute(meters, millis);
        } catch (RestClientException ignored) {
            return null;
        }
    }

    private Viewport resolveViewport(MapKey key) {
        var cached = cached(positions, key);
        if (cached != null) return cached.value();
        Point point = geocode(key.address());
        boolean approximate = point == null;
        if (approximate) point = validPoint(key.lat(), key.lng());
        Viewport result = point == null ? null : new Viewport(point.lat(), point.lng(), approximate);
        remember(positions, key, result, approximate ? APPROXIMATE_CACHE_AGE : CACHE_AGE, MAX_IMAGES);
        return result;
    }

    public boolean includesTile(Viewport view, int zoom, int x, int y) {
        return view != null && zoom >= MIN_TILE_ZOOM && zoom <= MAX_TILE_ZOOM
                && intersects(zoom, x, y, view.latitude() - TILE_MARGIN_DEGREES,
                    view.longitude() - TILE_MARGIN_DEGREES, view.latitude() + TILE_MARGIN_DEGREES,
                    view.longitude() + TILE_MARGIN_DEGREES);
    }

    public boolean includesDirectoryTile(int zoom, int x, int y) {
        // Vùng đệm để tải đủ ô quanh khung nhìn trên thiết bị lớn.
        return zoom >= 5 && zoom <= MAX_TILE_ZOOM && intersects(zoom, x, y, -15, 70, 43, 145);
    }

    private static boolean intersects(int zoom, int x, int y,
                                      double minLat, double minLng, double maxLat, double maxLng) {
        int count = 1 << zoom;
        if (x < 0 || x >= count || y < 0 || y >= count) return false;
        double west = x * 360.0 / count - 180;
        double east = (x + 1) * 360.0 / count - 180;
        double north = tileLatitude(y, count);
        double south = tileLatitude(y + 1, count);
        return west <= maxLng && east >= minLng && south <= maxLat && north >= minLat;
    }

    public Tile tile(TileLayer layer, int zoom, int x, int y) {
        if (tileKey.isBlank()) return null;
        TileKey key = new TileKey(layer, zoom, x, y);
        var cached = cached(tiles, key);
        if (cached != null) return cached.value();
        try {
            byte[] bytes = vietmap.get()
                    .uri("/maps/tiles/{style}/{z}/{x}/{y}.png?apikey={key}", layer.vietmapPath, zoom, x, y, tileKey)
                    .exchange((request, response) -> readImage(response));
            MediaType type = imageType(bytes);
            if (type == null) return null;
            Tile tile = new Tile(bytes, type);
            remember(tiles, key, tile, CACHE_AGE, MAX_TILES);
            return tile;
        } catch (RestClientException ignored) {
            // The upstream URI contains the server credential.
            return null;
        }
    }

    private static double tileLatitude(int y, int count) {
        return Math.toDegrees(Math.atan(Math.sinh(Math.PI * (1 - 2.0 * y / count))));
    }

    private static byte[] readImage(ClientHttpResponse response) throws IOException {
        if (!response.getStatusCode().is2xxSuccessful()) return null;
        byte[] body = response.getBody().readNBytes(MAX_IMAGE_BYTES + 1);
        return body.length <= MAX_IMAGE_BYTES ? body : null;
    }

    private static MediaType imageType(byte[] body) {
        if (body == null || body.length < 8) return null;
        if ((body[0] & 0xff) == 0xff && (body[1] & 0xff) == 0xd8 && (body[2] & 0xff) == 0xff) {
            return MediaType.IMAGE_JPEG;
        }
        if ((body[0] & 0xff) == 0x89 && body[1] == 'P' && body[2] == 'N' && body[3] == 'G') {
            return MediaType.IMAGE_PNG;
        }
        return null;
    }

    private static MapKey mapKey(San court) {
        return new MapKey(court.getId(), court.getDiaChi() == null ? "" : court.getDiaChi().strip(),
                court.getLatitude(), court.getLongitude());
    }

    private static <K, V> Cached<V> cached(LinkedHashMap<K, Cached<V>> cache, K key) {
        synchronized (cache) {
            var entry = cache.get(key);
            return entry != null && entry.expires().isAfter(Instant.now()) ? entry : null;
        }
    }

    private static <K, V> void remember(LinkedHashMap<K, Cached<V>> cache, K key, V value, Duration age, int limit) {
        synchronized (cache) {
            cache.put(key, new Cached<>(value, Instant.now().plus(age)));
            while (cache.size() > limit) cache.pollFirstEntry();
        }
    }

    private Point geocode(String address) {
        String normalized = normalize(address);
        if (searchKey.isBlank() || !normalized.matches("^[0-9]+[a-z/0-9]* .+,.+")) return null;
        try {
            JsonNode results = vietmap.get()
                    .uri("/api/search/v4?apikey={key}&text={address}&display_type=2", searchKey, address)
                    .retrieve().body(JsonNode.class);
            if (results == null || !results.isArray()) return null;
            String ref = null;
            for (JsonNode hit : results) {
                if (!normalized.equals(normalize(hit.path("display").asText()))) continue;
                String candidate = hit.path("ref_id").asText();
                if (candidate.isBlank() || (ref != null && !ref.equals(candidate))) return null;
                ref = candidate;
            }
            if (ref == null) return null;
            JsonNode place = lookupPlace(ref);
            if (place == null || !normalized.equals(normalize(place.path("display").asText()))) return null;
            return validPoint(place.path("lat").asDouble(Double.NaN), place.path("lng").asDouble(Double.NaN));
        } catch (RestClientException ignored) {
            return null;
        }
    }

    private JsonNode lookupPlace(String ref) {
        return vietmap.get().uri("/api/place/v4?apikey={key}&refid={ref}", searchKey, ref)
                .retrieve().body(JsonNode.class);
    }

    static String normalize(String address) {
        return Normalizer.normalize(address.toLowerCase(Locale.ROOT), Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "").replace('đ', 'd')
                .replaceAll("\\b(tp\\.?|thanh pho)\\s+", "")
                .replaceAll("\\s*,\\s*", ",").replaceAll("\\s+", " ").strip();
    }

    static Point validPoint(Double lat, Double lng) {
        if (lat == null || lng == null || !Double.isFinite(lat) || !Double.isFinite(lng)
                || Math.abs(lat) > 85.05112878 || Math.abs(lng) > 180 || (lat == 0 && lng == 0)) return null;
        return new Point(lat, lng);
    }

    record Point(double lat, double lng) {}
    record PlaceMatch(String ref, String name, String display) {}
    record RoadRoute(double meters, double millis) {}
    private record MapKey(Long courtId, String address, Double lat, Double lng) {}
    private record TileKey(TileLayer layer, int zoom, int x, int y) {}
    private record Cached<T>(T value, Instant expires) {}
    public record Viewport(double latitude, double longitude, boolean approximate) {}
    public record Tile(byte[] body, MediaType contentType) {}

    public enum TileLayer {
        STREET("tm"), SATELLITE("st");

        private final String vietmapPath;

        TileLayer(String vietmapPath) {
            this.vietmapPath = vietmapPath;
        }
    }
}
