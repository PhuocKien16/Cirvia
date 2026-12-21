package vn.cirvia.users.dto;

import vn.cirvia.users.entity.User;

import java.time.Instant;

public class PublicUserProfileDto {

    private Long id;
    private String displayName;
    private String bio;
    private String avatarId;
    private Instant createdAt;
    private long totalPostCount;
    private Long friendsCount;

    @com.fasterxml.jackson.annotation.JsonInclude(com.fasterxml.jackson.annotation.JsonInclude.Include.NON_NULL)
    public Long getFriendsCount() { return friendsCount; }
    public void setFriendsCount(Long value) { friendsCount = value; }

    public PublicUserProfileDto() {
    }

    public PublicUserProfileDto(Long id, String displayName, String bio, String avatarId, Instant createdAt, long totalPostCount) {
        this.id = id;
        this.displayName = displayName;
        this.bio = bio;
        this.avatarId = avatarId;
        this.createdAt = createdAt;
        this.totalPostCount = totalPostCount;
    }

    public static PublicUserProfileDto fromEntity(User user, long totalPostCount) {
        if (user == null) {
            return null;
        }
        return new PublicUserProfileDto(
                user.getId(),
                user.getDisplayName(),
                user.getBio(),
                user.getAvatarId(),
                user.getCreatedAt(),
                totalPostCount
        );
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getDisplayName() {
        return displayName;
    }

    public void setDisplayName(String displayName) {
        this.displayName = displayName;
    }

    public String getBio() {
        return bio;
    }

    public void setBio(String bio) {
        this.bio = bio;
    }

    public String getAvatarId() {
        return avatarId;
    }

    public void setAvatarId(String avatarId) {
        this.avatarId = avatarId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }

    public long getTotalPostCount() {
        return totalPostCount;
    }

    public void setTotalPostCount(long totalPostCount) {
        this.totalPostCount = totalPostCount;
    }
}

