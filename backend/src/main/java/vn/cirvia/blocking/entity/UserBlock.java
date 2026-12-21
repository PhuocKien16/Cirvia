package vn.cirvia.blocking.entity;

import jakarta.persistence.*;
import java.time.Instant;
import vn.cirvia.users.entity.User;

@Entity
@Table(name = "user_blocks", uniqueConstraints = @UniqueConstraint(
        name = "uq_user_block_direction", columnNames = {"blocker_id", "blocked_id"}))
public class UserBlock {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "blocker_id", nullable = false)
    private User blocker;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "blocked_id", nullable = false)
    private User blocked;
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected UserBlock() {}
    public UserBlock(User blocker, User blocked, Instant createdAt) {
        this.blocker = blocker;
        this.blocked = blocked;
        this.createdAt = createdAt;
    }
}
