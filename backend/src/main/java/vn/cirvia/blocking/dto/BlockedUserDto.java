package vn.cirvia.blocking.dto;

import java.time.Instant;

public record BlockedUserDto(Long userId, String displayName, String avatarId, Instant blockedAt) {}
