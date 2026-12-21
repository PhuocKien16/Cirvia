package vn.cirvia.chat.entity;

import jakarta.persistence.*;
import java.time.Instant;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;

@Entity
@Table(name = "chat_conversations", uniqueConstraints=@UniqueConstraint(name="uq_chat_pair",columnNames={"user_low_id","user_high_id"}))
public class ChatConversation {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long userLowId;
    private Long userHighId;
    private long lastMessageSequence;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant lastActivityAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant createdAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant updatedAt;

    public Long getId() { return id; }
    public void setId(Long value) { this.id = value; }
    public Long getUserLowId() { return userLowId; }
    public void setUserLowId(Long value) { this.userLowId = value; }
    public Long getUserHighId() { return userHighId; }
    public void setUserHighId(Long value) { this.userHighId = value; }
    public long getLastMessageSequence() { return lastMessageSequence; }
    public void setLastMessageSequence(long value) { this.lastMessageSequence = value; }
    public Instant getLastActivityAt() { return lastActivityAt; }
    public void setLastActivityAt(Instant value) { this.lastActivityAt = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant value) { this.updatedAt = value; }

}

