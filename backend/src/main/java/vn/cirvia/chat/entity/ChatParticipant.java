package vn.cirvia.chat.entity;

import jakarta.persistence.*;
import java.time.Instant;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;
import java.io.Serializable;
import java.util.Objects;

@Entity
@Table(name = "chat_participants")
@IdClass(ChatParticipant.Key.class)
public class ChatParticipant {
    @Id
    private Long conversationId;
    @Id
    private Long userId;
    @Column(columnDefinition="tinyint")
    private int participantSlot;
    private Long userLowId;
    private Long userHighId;
    private long lastReadSequence;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant lastReadAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant lastActivityAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant joinedAt;

    public Long getConversationId() { return conversationId; }
    public void setConversationId(Long value) { this.conversationId = value; }
    public Long getUserId() { return userId; }
    public void setUserId(Long value) { this.userId = value; }
    public int getParticipantSlot() { return participantSlot; }
    public void setParticipantSlot(int value) { this.participantSlot = value; }
    public Long getUserLowId() { return userLowId; }
    public void setUserLowId(Long value) { this.userLowId = value; }
    public Long getUserHighId() { return userHighId; }
    public void setUserHighId(Long value) { this.userHighId = value; }
    public long getLastReadSequence() { return lastReadSequence; }
    public void setLastReadSequence(long value) { this.lastReadSequence = value; }
    public Instant getLastReadAt() { return lastReadAt; }
    public void setLastReadAt(Instant value) { this.lastReadAt = value; }
    public Instant getLastActivityAt() { return lastActivityAt; }
    public void setLastActivityAt(Instant value) { this.lastActivityAt = value; }
    public Instant getJoinedAt() { return joinedAt; }
    public void setJoinedAt(Instant value) { this.joinedAt = value; }

    public static class Key implements Serializable {
        private Long conversationId;
        private Long userId;
        public Key() {}
        public Key(Long conversationId, Long userId) { this.conversationId = conversationId; this.userId = userId; }
        @Override public boolean equals(Object other) {
            return other instanceof Key key && Objects.equals(conversationId, key.conversationId) && Objects.equals(userId, key.userId);
        }
        @Override public int hashCode() { return Objects.hash(conversationId, userId); }
    }

}

