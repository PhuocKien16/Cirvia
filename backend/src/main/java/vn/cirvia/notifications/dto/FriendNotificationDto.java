package vn.cirvia.notifications.dto;

import java.time.Instant;
import vn.cirvia.notifications.entity.FriendNotification.Type;
import vn.cirvia.users.dto.UserSearchDto;

public record FriendNotificationDto(Long id, Type type, UserSearchDto actor, Long requestId,
        Long requestVersion, boolean actionable, Instant createdAt, Instant readAt) {}
