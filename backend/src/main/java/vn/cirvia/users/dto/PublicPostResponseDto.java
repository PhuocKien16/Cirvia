package vn.cirvia.users.dto;

import vn.cirvia.posts.dto.PostResponseDto;
import java.time.Instant;

// Deliberately excludes the author's email and any account administration data.
public record PublicPostResponseDto(
        Long id, Long authorId, String authorDisplayName, String authorAvatarId,
        String text, String imageUrl, String locationName, Instant createdAt,
        long likeCount, long commentCount, boolean isLiked, boolean isSaved, boolean canSave,
        java.util.List<vn.cirvia.posts.dto.PostMediaDto> media) {
    public static PublicPostResponseDto from(PostResponseDto post) {
        return new PublicPostResponseDto(post.getId(), post.getAuthorId(), post.getAuthorDisplayName(),
                post.getAuthorAvatarId(), post.getText(), post.getImageUrl(), post.getLocationName(),
                post.getCreatedAt(), post.getLikeCount(), post.getCommentCount(), post.isLiked(), post.isSaved(), post.getCanSave(), post.getMedia());
    }
}
