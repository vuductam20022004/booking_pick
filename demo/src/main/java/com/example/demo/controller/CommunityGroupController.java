package com.example.demo.controller;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.CommunityGroupService;
import com.example.demo.service.CommunityGroupService.Group;
import com.example.demo.service.CommunityGroupService.Member;
import com.example.demo.service.CommunityGroupService.Message;
import com.example.demo.service.CommunityGroupService.MessagePage;
import com.example.demo.service.CommunityGroupService.Scope;
import com.example.demo.service.CommunityGroupService.Visibility;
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
@RequestMapping("/api/community/groups")
public class CommunityGroupController {
    private final CommunityGroupService groups;
    private final IUserService users;

    public CommunityGroupController(CommunityGroupService groups, IUserService users) {
        this.groups = groups;
        this.users = users;
    }

    @GetMapping
    public List<Group> list(@AuthenticationPrincipal UserDetails user,
                            @RequestParam(defaultValue = "DISCOVER") Scope scope,
                            @RequestParam(defaultValue = "") String q,
                            @RequestParam(defaultValue = "0") int page) {
        return groups.list(userId(user), scope, q, page);
    }

    @PostMapping
    public Group create(@AuthenticationPrincipal UserDetails user, @Valid @RequestBody CreateGroup request) {
        return groups.create(userId(user), request.clientId(), request.name(), request.description(),
                request.region(), request.visibility());
    }

    @GetMapping("/{groupId}")
    public Group detail(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId) {
        return groups.detail(userId(user), groupId);
    }

    @PutMapping("/{groupId}/membership")
    public Group join(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId) {
        return groups.join(userId(user), groupId);
    }

    @DeleteMapping("/{groupId}/membership")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void leave(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId) {
        groups.leave(userId(user), groupId);
    }

    @GetMapping("/{groupId}/members")
    public List<Member> members(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                                @RequestParam(defaultValue = "0") int page) {
        return groups.members(userId(user), groupId, page);
    }

    @PutMapping("/{groupId}/members/{targetId}/invitation")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void invite(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                       @PathVariable long targetId) {
        groups.invite(userId(user), groupId, targetId);
    }

    @DeleteMapping("/{groupId}/members/{targetId}/invitation")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void revoke(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                       @PathVariable long targetId) {
        groups.revokeInvitation(userId(user), groupId, targetId);
    }

    @PutMapping("/{groupId}/invitation")
    public Group accept(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId) {
        return groups.accept(userId(user), groupId);
    }

    @DeleteMapping("/{groupId}/invitation")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void decline(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId) {
        groups.decline(userId(user), groupId);
    }

    @DeleteMapping("/{groupId}/members/{targetId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void remove(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                       @PathVariable long targetId) {
        groups.remove(userId(user), groupId, targetId);
    }

    @PutMapping("/{groupId}/owner/{targetId}")
    public Group transfer(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                          @PathVariable long targetId) {
        return groups.transfer(userId(user), groupId, targetId);
    }

    @GetMapping("/{groupId}/messages")
    public MessagePage messages(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                                @RequestParam(required = false) Long before,
                                @RequestParam(required = false) Long after) {
        return groups.messages(userId(user), groupId, before, after);
    }

    @PostMapping("/{groupId}/messages")
    public Message send(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                        @Valid @RequestBody SendMessage request) {
        return groups.send(userId(user), groupId, request.clientId(), request.body());
    }

    @PutMapping("/{groupId}/messages/{messageId}/hidden")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void hide(@AuthenticationPrincipal UserDetails user, @PathVariable long groupId,
                     @PathVariable long messageId) {
        groups.hide(userId(user), groupId, messageId);
    }

    private long userId(UserDetails user) {
        if (user == null) throw new BusinessException(ErrorCode.UNAUTHORIZED);
        return users.getByEmail(user.getUsername()).getId();
    }

    public record CreateGroup(@NotNull UUID clientId, @NotBlank @Size(max = 80) String name,
                              @Size(max = 300) String description, @Size(max = 80) String region,
                              @NotNull Visibility visibility) {}
    public record SendMessage(@NotNull UUID clientId, @NotBlank @Size(max = 1000) String body) {}
}
