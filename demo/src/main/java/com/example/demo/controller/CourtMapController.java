package com.example.demo.controller;

import com.example.demo.repository.SanRepository;
import com.example.demo.service.CourtMapService;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;

@RestController
public class CourtMapController {
    private final SanRepository courts;
    private final CourtMapService maps;

    public CourtMapController(SanRepository courts, CourtMapService maps) {
        this.courts = courts;
        this.maps = maps;
    }

    @GetMapping("/api/sans/{clubId}/map")
    public ResponseEntity<CourtMapService.Viewport> viewport(@PathVariable long clubId) {
        var court = courts.findById(clubId).orElse(null);
        if (court == null) return ResponseEntity.notFound().build();
        var viewport = maps.viewport(court);
        return viewport == null
                ? ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build()
                : ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(viewport);
    }

    @GetMapping("/api/sans/{clubId}/map/tiles/{zoom}/{x}/{y}")
    public ResponseEntity<byte[]> tile(@PathVariable long clubId, @PathVariable int zoom,
                                        @PathVariable int x, @PathVariable int y,
                                        @RequestParam(defaultValue = "satellite") String layer) {
        var mapLayer = switch (layer) {
            case "street" -> CourtMapService.TileLayer.STREET;
            case "satellite" -> CourtMapService.TileLayer.SATELLITE;
            default -> null;
        };
        if (mapLayer == null) return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).build();
        var court = courts.findById(clubId).orElse(null);
        if (court == null || !maps.includesTile(maps.viewport(court), zoom, x, y)) {
            return ResponseEntity.notFound().cacheControl(CacheControl.noStore()).build();
        }
        return tileResponse(maps.tile(mapLayer, zoom, x, y));
    }

    @GetMapping("/api/sans/map/tiles/{zoom}/{x}/{y}")
    public ResponseEntity<byte[]> directoryTile(@PathVariable int zoom, @PathVariable int x, @PathVariable int y) {
        if (!maps.includesDirectoryTile(zoom, x, y)) {
            return ResponseEntity.notFound().cacheControl(CacheControl.noStore()).build();
        }
        return tileResponse(maps.tile(CourtMapService.TileLayer.STREET, zoom, x, y));
    }

    private ResponseEntity<byte[]> tileResponse(CourtMapService.Tile tile) {
        return tile == null
                ? ResponseEntity.status(HttpStatus.BAD_GATEWAY).cacheControl(CacheControl.noStore()).build()
                : ResponseEntity.ok().contentType(tile.contentType())
                        .cacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePublic())
                        .body(tile.body());
    }

    @GetMapping(value = "/api/sans/{clubId}/map.png", produces = MediaType.IMAGE_PNG_VALUE)
    public ResponseEntity<byte[]> preview(@PathVariable long clubId) {
        return courts.findById(clubId).map(court -> {
            byte[] png = maps.preview(court);
            return png == null ? ResponseEntity.noContent().cacheControl(CacheControl.noStore()).<byte[]>build()
                    : ResponseEntity.ok().contentType(MediaType.IMAGE_PNG)
                    .cacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePublic())
                    .body(png);
        }).orElseGet(() -> ResponseEntity.notFound().build());
    }
}
