package vn.cirvia.friends.entity;

import jakarta.persistence.*;
import vn.cirvia.users.entity.User;
import java.time.Instant;

@Entity
@Table(name = "friendships", uniqueConstraints =
        @UniqueConstraint(name = "uq_friendship_pair", columnNames = {"user_low_id", "user_high_id"}))
public class Friendship {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "requester_id", nullable = false)
    private User requester;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "addressee_id", nullable = false)
    private User addressee;
    @Column(name = "user_low_id", nullable = false)
    private Long userLowId;
    @Column(name = "user_high_id", nullable = false)
    private Long userHighId;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 20)
    private FriendshipStatus status;
    @Version @Column(nullable = false)
    private Long version;
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
    @Column(name = "responded_at")
    private Instant respondedAt;

    public Long getId() { return id; }
    public User getRequester() { return requester; }
    public void setRequester(User value) { requester = value; }
    public User getAddressee() { return addressee; }
    public void setAddressee(User value) { addressee = value; }
    public Long getUserLowId() { return userLowId; }
    public void setUserLowId(Long value) { userLowId = value; }
    public Long getUserHighId() { return userHighId; }
    public void setUserHighId(Long value) { userHighId = value; }
    public FriendshipStatus getStatus() { return status; }
    public void setStatus(FriendshipStatus value) { status = value; }
    public Long getVersion() { return version; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { createdAt = value; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant value) { updatedAt = value; }
    public Instant getRespondedAt() { return respondedAt; }
    public void setRespondedAt(Instant value) { respondedAt = value; }
}
