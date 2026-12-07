package com.example.demo.security;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;

import java.util.Collection;
import java.util.List;

/**
 * Danh tính Chủ sân đã xác thực từ JWT (ROLE_OWNER).
 */
public record OwnerPrincipal(Long id, String email) {

    public Collection<? extends GrantedAuthority> authorities() {
        return List.of(new SimpleGrantedAuthority("ROLE_OWNER"));
    }
}
