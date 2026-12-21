package vn.cirvia.notifications.entity;

import jakarta.persistence.*;
import java.time.Instant;
import vn.cirvia.friends.entity.Friendship;
import vn.cirvia.users.entity.User;

@Entity
@Table(name = "friend_notifications", uniqueConstraints = @UniqueConstraint(
        name = "uq_friend_notification_event", columnNames = {"friendship_id", "request_version", "type"}))
public class FriendNotification {
    public enum Type { FRIEND_REQUEST, FRIEND_ACCEPTED }
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "recipient_id", nullable = false)
    private User recipient;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "actor_id", nullable = false)
    private User actor;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "friendship_id", nullable = false)
    private Friendship friendship;
    @Column(name = "request_version", nullable = false)
    private Long requestVersion;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 24)
    private Type type;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt;
    @Column(name = "read_at")
    private Instant readAt;

    protected FriendNotification() {}
    public FriendNotification(User recipient, User actor, Friendship friendship, Long version, Type type, Instant at) {
        this.recipient = recipient;
        this.actor = actor;
        this.friendship = friendship;
        this.requestVersion = version;
        this.type = type;
        this.createdAt = at;
    }
    public Long getId() { return id; }
    public User getRecipient() { return recipient; }
    public User getActor() { return actor; }
    public Friendship getFriendship() { return friendship; }
    public Long getRequestVersion() { return requestVersion; }
    public Type getType() { return type; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getReadAt() { return readAt; }
}
