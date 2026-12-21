package vn.cirvia.comments.dto;

import java.time.Instant;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.posts.entity.PostVisibility;

public record AdminCommentDto(Long id, Long postId, Long authorId, String authorDisplayName,
        String authorAvatarId, String text, Long parentCommentId, PostVisibility visibility, Instant createdAt) {
    public static AdminCommentDto from(Comment c) {
        return new AdminCommentDto(c.getId(), c.getPost().getId(), c.getAuthor().getId(),
                c.getAuthor().getDisplayName(), c.getAuthor().getAvatarId(), c.getText(),
                c.getParentComment() == null ? null : c.getParentComment().getId(), c.getVisibility(), c.getCreatedAt());
    }
}
