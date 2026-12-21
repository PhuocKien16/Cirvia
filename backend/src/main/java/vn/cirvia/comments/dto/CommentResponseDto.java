package vn.cirvia.comments.dto;

import vn.cirvia.comments.entity.Comment;

import java.time.Instant;

public class CommentResponseDto {

    private Long id;
    private Long postId;
    private Long authorId;
    private String authorDisplayName;
    private String authorAvatarId;
    private String text;
    private Long parentCommentId;
    private Instant createdAt;
    private boolean isAuthor;
    private vn.cirvia.likes.dto.ReactionSummaryDto reactionSummary;
    public vn.cirvia.likes.dto.ReactionSummaryDto getReactionSummary() { return reactionSummary; }
    public void setReactionSummary(vn.cirvia.likes.dto.ReactionSummaryDto value) { reactionSummary=value; }

    public CommentResponseDto() {
    }

    public static CommentResponseDto fromEntity(Comment comment, Long postAuthorId) {
        CommentResponseDto dto = new CommentResponseDto();
        dto.setId(comment.getId());
        dto.setPostId(comment.getPost().getId());
        dto.setAuthorId(comment.getAuthor().getId());
        dto.setAuthorDisplayName(comment.getAuthor().getDisplayName());
        dto.setAuthorAvatarId(comment.getAuthor().getAvatarId());
        dto.setText(comment.getText());
        if (comment.getParentComment() != null) {
            dto.setParentCommentId(comment.getParentComment().getId());
        }
        dto.setCreatedAt(comment.getCreatedAt());
        dto.setAuthor(postAuthorId != null && postAuthorId.equals(comment.getAuthor().getId()));
        return dto;
    }

    // Getters and Setters
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getPostId() {
        return postId;
    }

    public void setPostId(Long postId) {
        this.postId = postId;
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

    public Long getParentCommentId() {
        return parentCommentId;
    }

    public void setParentCommentId(Long parentCommentId) {
        this.parentCommentId = parentCommentId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }

    public boolean isAuthor() {
        return isAuthor;
    }

    public void setAuthor(boolean author) {
        isAuthor = author;
    }
}

