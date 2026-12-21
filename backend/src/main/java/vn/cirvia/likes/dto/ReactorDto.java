package vn.cirvia.likes.dto;

import vn.cirvia.likes.ReactionType;

/** Public projection only. avatarUrl reuses the existing public User avatar reference. */
public record ReactorDto(long userId, String displayName, String avatarUrl, ReactionType reactionType) {}
