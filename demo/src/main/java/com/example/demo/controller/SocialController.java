package com.example.demo.controller;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.SocialService;
import com.example.demo.service.SocialService.Contact;
import com.example.demo.service.SocialService.Message;
import com.example.demo.service.SocialService.State;
import com.example.demo.service.iservice.IUserService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/social")
public class SocialController {
    private final SocialService social;
    private final IUserService users;

    public SocialController(SocialService social, IUserService users) {
        this.social = social;
        this.users = users;
    }

    @GetMapping("/people")
    public List<Contact> search(@AuthenticationPrincipal UserDetails user, @RequestParam String q,
                                @RequestParam(defaultValue = "0") int page) {
        return social.search(userId(user), q, page);
    }

    @GetMapping("/friends")
    public List<Contact> contacts(@AuthenticationPrincipal UserDetails user,
                                  @RequestParam(defaultValue = "FRIEND") State state,
                                  @RequestParam(defaultValue = "0") int page) {
        return social.contacts(userId(user), state, page);
    }

    @PutMapping("/friends/{peerId}/request")
    public Contact request(@AuthenticationPrincipal UserDetails user, @PathVariable long peerId) {
        return social.request(userId(user), peerId);
    }

    @PutMapping("/friends/{peerId}/accept")
    public Contact accept(@AuthenticationPrincipal UserDetails user, @PathVariable long peerId) {
        return social.accept(userId(user), peerId);
    }

    @DeleteMapping("/friends/{peerId}/request")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void dismiss(@AuthenticationPrincipal UserDetails user, @PathVariable long peerId) {
        social.dismiss(userId(user), peerId);
    }

    @GetMapping("/friends/{peerId}/messages")
    public List<Message> messages(@AuthenticationPrincipal UserDetails user, @PathVariable long peerId,
                                  @RequestParam(required = false) Long after,
                                  @RequestParam(required = false) Long before) {
        return social.messages(userId(user), peerId, after, before);
    }

    @PostMapping("/friends/{peerId}/messages")
    public Message send(@AuthenticationPrincipal UserDetails user, @PathVariable long peerId,
                        @Valid @RequestBody SendMessage request) {
        return social.send(userId(user), peerId, request.clientId(), request.body());
    }

    private long userId(UserDetails user) {
        if (user == null) throw new BusinessException(ErrorCode.UNAUTHORIZED);
        return users.getByEmail(user.getUsername()).getId();
    }

    public record SendMessage(@NotNull UUID clientId, @NotBlank @Size(max = 1000) String body) {}
}
