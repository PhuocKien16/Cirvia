package vn.cirvia.friends.dto;

import java.time.Instant;

/** Projection of the other participant, never an account entity or credential. */
public record FriendDto(Long userId, String displayName, String bio, String avatarId,
                        Instant friendsSince, Long version) {}
