package vn.cirvia.friends.dto;

import vn.cirvia.users.dto.UserSearchDto;
import vn.cirvia.friends.entity.FriendshipStatus;
import java.time.Instant;

public record FriendRequestDto(Long id, Long version, UserSearchDto requester, UserSearchDto addressee,
                               FriendshipStatus status, Instant createdAt, Instant updatedAt, Instant respondedAt) {}
