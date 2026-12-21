package vn.cirvia.likes.entity;

import jakarta.persistence.Embeddable;
import java.io.Serializable;
import java.util.Objects;

@Embeddable
public class CommentReactionId implements Serializable {
    @jakarta.persistence.Column(name="user_id") private Long userId;
    @jakarta.persistence.Column(name="comment_id") private Long commentId;
    public CommentReactionId() {}
    public CommentReactionId(Long userId,Long commentId) { this.userId=userId;this.commentId=commentId; }
    public Long getUserId() { return userId; }
    public Long getCommentId() { return commentId; }
    @Override public boolean equals(Object other) {
        return other instanceof CommentReactionId id && Objects.equals(userId,id.userId) && Objects.equals(commentId,id.commentId);
    }
    @Override public int hashCode() { return Objects.hash(userId,commentId); }
}
