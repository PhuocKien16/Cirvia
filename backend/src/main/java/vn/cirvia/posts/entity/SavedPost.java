package vn.cirvia.posts.entity;

import jakarta.persistence.*;
import java.time.Instant;
import vn.cirvia.users.entity.User;

@Entity
@Table(name = "saved_posts", uniqueConstraints = @UniqueConstraint(name = "uq_saved_post_user_post", columnNames = {"user_id", "post_id"}))
public class SavedPost {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", nullable = false, foreignKey = @ForeignKey(name = "fk_saved_post_user"))
    private User user;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "post_id", nullable = false, foreignKey = @ForeignKey(name = "fk_saved_post_post"))
    private Post post;
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
    protected SavedPost() {}
    public SavedPost(User user, Post post, Instant createdAt) {
        this.user = user; this.post = post; this.createdAt = createdAt;
    }
    public Long getId() { return id; }
}
