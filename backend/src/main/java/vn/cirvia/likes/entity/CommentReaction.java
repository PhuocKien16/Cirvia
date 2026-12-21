package vn.cirvia.likes.entity;

import jakarta.persistence.*;
import java.time.Instant;
import vn.cirvia.likes.ReactionType;

@Entity @Table(name="comment_reactions")
public class CommentReaction {
    @EmbeddedId private CommentReactionId id;
    @ManyToOne(fetch=FetchType.LAZY) @JoinColumn(name="user_id",insertable=false,updatable=false,nullable=false)
    private vn.cirvia.users.entity.User user;
    @ManyToOne(fetch=FetchType.LAZY) @JoinColumn(name="comment_id",insertable=false,updatable=false,nullable=false)
    private vn.cirvia.comments.entity.Comment comment;
    @Enumerated(EnumType.STRING)
    @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR)
    @Column(name="reaction_type",nullable=false,length=8) private ReactionType reactionType;
    @Column(nullable=false) private Instant createdAt=Instant.now();
    protected CommentReaction() {}
    public CommentReaction(CommentReactionId id,ReactionType type) { this.id=id;this.reactionType=type; }
    public CommentReactionId getId() { return id; }
    public ReactionType getReactionType() { return reactionType; }
    public Instant getCreatedAt() { return createdAt; }
}
