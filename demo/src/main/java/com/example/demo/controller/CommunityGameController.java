package com.example.demo.controller;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.CommunityGameService;
import com.example.demo.service.CommunityGameService.Game;
import com.example.demo.service.iservice.IUserService;
import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonProperty;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;

@RestController
@RequestMapping("/api/community")
public class CommunityGameController {
    private final CommunityGameService games;
    private final IUserService users;

    public CommunityGameController(CommunityGameService games, IUserService users) {
        this.games = games;
        this.users = users;
    }

    @GetMapping("/games")
    public List<Game> list(@AuthenticationPrincipal UserDetails user,
                           @RequestParam(defaultValue = "false") boolean mine,
                           @RequestParam(defaultValue = "false") boolean available,
                           @RequestParam(defaultValue = "0") int page) {
        return games.list(userId(user), mine, available, page);
    }

    @GetMapping("/games/{gameId}")
    public Game detail(@AuthenticationPrincipal UserDetails user, @PathVariable long gameId) {
        return games.detail(userId(user), gameId);
    }

    @GetMapping("/booking-slots/{slotId}/game")
    public ResponseEntity<Game> forSlot(@AuthenticationPrincipal UserDetails user, @PathVariable long slotId) {
        Game game = games.forSlot(userId(user), slotId);
        return game == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(game);
    }

    @PostMapping("/booking-slots/{slotId}/game")
    public Game create(@AuthenticationPrincipal UserDetails user, @PathVariable long slotId,
                       @Valid @RequestBody CreateGame request) {
        return games.create(userId(user), slotId, request.capacity(), request.note());
    }

    @PutMapping("/games/{gameId}/membership")
    public Game join(@AuthenticationPrincipal UserDetails user, @PathVariable long gameId) {
        return games.join(userId(user), gameId);
    }

    @DeleteMapping("/games/{gameId}/membership")
    public Game leave(@AuthenticationPrincipal UserDetails user, @PathVariable long gameId) {
        return games.leave(userId(user), gameId);
    }

    @PutMapping("/games/{gameId}/close")
    public Game close(@AuthenticationPrincipal UserDetails user, @PathVariable long gameId) {
        return games.close(userId(user), gameId);
    }

    private long userId(UserDetails user) {
        if (user == null) throw new BusinessException(ErrorCode.UNAUTHORIZED);
        return users.getByEmail(user.getUsername()).getId();
    }

    public record CreateGame(@NotNull @Min(1) @Max(20) Integer capacity, @Size(max = 240) String note) {
        @JsonCreator
        public static CreateGame fromJson(@JsonProperty("capacity") BigDecimal capacity,
                                          @JsonProperty("note") String note) {
            return new CreateGame(capacity == null ? null : capacity.intValueExact(), note);
        }
    }
}
