package vn.cirvia.users.dto;

/** Public projection: search never loads credentials or computes post counts. */
public record UserSearchDto(Long id, String displayName, String bio, String avatarId) {
}
