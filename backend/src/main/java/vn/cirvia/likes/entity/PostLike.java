package vn.cirvia.likes.entity;

import jakarta.persistence.*;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.users.entity.User;

import java.time.Instant;

@Entity
@Table(name = "post_likes")
public class PostLike {
    @Enumerated(EnumType.STRING)
    @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR)
    @Column(name="reaction_type",nullable=false,length=8)
    private vn.cirvia.likes.ReactionType reactionType=vn.cirvia.likes.ReactionType.LIKE;

    public vn.cirvia.likes.ReactionType getReactionType() { return reactionType; }
    public void setReactionType(vn.cirvia.likes.ReactionType value) { reactionType=value; }

    @EmbeddedId
    private PostLikeId id;

    @ManyToOne(fetch = FetchType.LAZY)
    @MapsId("userId")
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @ManyToOne(fetch = FetchType.LAZY)
    @MapsId("postId")
    @JoinColumn(name = "post_id", nullable = false)
    private Post post;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    public PostLike() {
    }

    public PostLike(User user, Post post) {
        this.id = new PostLikeId(user.getId(), post.getId());
        this.user = user;
        this.post = post;
        this.createdAt = Instant.now();
    }

    public PostLikeId getId() {
        return id;
    }

    public void setId(PostLikeId id) {
        this.id = id;
    }

    public User getUser() {
        return user;
    }

    public void setUser(User user) {
        this.user = user;
    }

    public Post getPost() {
        return post;
    }

    public void setPost(Post post) {
        this.post = post;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }
}

