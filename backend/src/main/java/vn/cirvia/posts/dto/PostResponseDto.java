package vn.cirvia.posts.dto;

import com.fasterxml.jackson.annotation.JsonProperty;
import vn.cirvia.posts.entity.Post;

import java.time.Instant;

public class PostResponseDto {

    private Long id;
    private Long authorId;
    private String authorDisplayName;
    private String authorEmail;
    private String authorAvatarId;
    private String text;
    private String imageUrl;
    private java.util.List<PostMediaDto> media = java.util.List.of();
    public java.util.List<PostMediaDto> getMedia() { return media; }
    public void setMedia(java.util.List<PostMediaDto> value) { media = java.util.List.copyOf(value); }
    private String locationName;
    private Instant createdAt;
    private long likeCount;
    private long commentCount;
    private boolean isLiked;
    private boolean isSaved;
    private boolean canSave;
    private vn.cirvia.likes.dto.ReactionSummaryDto reactionSummary;
    public vn.cirvia.likes.dto.ReactionSummaryDto getReactionSummary() { return reactionSummary; }
    public void setReactionSummary(vn.cirvia.likes.dto.ReactionSummaryDto value) { reactionSummary=value; }
    @JsonProperty("isSaved")
    public boolean isSaved() { return isSaved; }
    @JsonProperty("isSaved")
    public void setSaved(boolean value) { isSaved = value; }
    public boolean getCanSave() { return canSave; }
    public void setCanSave(boolean value) { canSave = value; }
    private vn.cirvia.posts.entity.PostVisibility visibility;

    public vn.cirvia.posts.entity.PostVisibility getVisibility() { return visibility; }
    public void setVisibility(vn.cirvia.posts.entity.PostVisibility visibility) { this.visibility = visibility; }

    public PostResponseDto() {
    }

    public static PostResponseDto fromEntity(Post post, long likeCount, long commentCount, boolean isLiked) {
        PostResponseDto dto = new PostResponseDto();
        dto.setId(post.getId());
        dto.setVisibility(post.getVisibility());
        dto.setAuthorId(post.getAuthor().getId());
        dto.setAuthorDisplayName(post.getAuthor().getDisplayName());
        dto.setAuthorEmail(post.getAuthor().getEmail());
        dto.setAuthorAvatarId(post.getAuthor().getAvatarId());
        dto.setText(post.getText());
        dto.setImageUrl(post.getImageUrl());
        if (post.getImageUrl() != null && !post.getImageUrl().isBlank()) {
            dto.setMedia(java.util.List.of(new PostMediaDto(null, "IMAGE", post.getImageUrl(), 0)));
        }
        dto.setLocationName(post.getLocationName());
        dto.setCreatedAt(post.getCreatedAt());
        dto.setLikeCount(likeCount);
        dto.setCommentCount(commentCount);
        dto.setLiked(isLiked);
        return dto;
    }

    // Getters and Setters
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getAuthorId() {
        return authorId;
    }

    public void setAuthorId(Long authorId) {
        this.authorId = authorId;
    }

    public String getAuthorDisplayName() {
        return authorDisplayName;
    }

    public void setAuthorDisplayName(String authorDisplayName) {
        this.authorDisplayName = authorDisplayName;
    }

    public String getAuthorEmail() {
        return authorEmail;
    }

    public void setAuthorEmail(String authorEmail) {
        this.authorEmail = authorEmail;
    }

    public String getAuthorAvatarId() {
        return authorAvatarId;
    }

    public void setAuthorAvatarId(String authorAvatarId) {
        this.authorAvatarId = authorAvatarId;
    }

    public String getText() {
        return text;
    }

    public void setText(String text) {
        this.text = text;
    }

    public String getImageUrl() {
        return imageUrl;
    }

    public void setImageUrl(String imageUrl) {
        this.imageUrl = imageUrl;
    }

    public String getLocationName() {
        return locationName;
    }

    public void setLocationName(String locationName) {
        this.locationName = locationName;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }

    public long getLikeCount() {
        return likeCount;
    }

    public void setLikeCount(long likeCount) {
        this.likeCount = likeCount;
    }

    public long getCommentCount() {
        return commentCount;
    }

    public void setCommentCount(long commentCount) {
        this.commentCount = commentCount;
    }

    @JsonProperty("isLiked")
    public boolean isLiked() {
        return isLiked;
    }

    @JsonProperty("isLiked")
    public void setLiked(boolean liked) {
        isLiked = liked;
    }
}

