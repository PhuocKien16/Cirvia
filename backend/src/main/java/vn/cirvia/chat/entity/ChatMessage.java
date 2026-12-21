package vn.cirvia.chat.entity;

import jakarta.persistence.*;
import java.time.Instant;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;

@Entity
@Table(name = "chat_messages", uniqueConstraints={
    @UniqueConstraint(name="uq_chat_message_sequence",columnNames={"conversation_id","message_sequence"}),
    @UniqueConstraint(name="uq_chat_client_message",columnNames={"conversation_id","sender_id","client_message_id"}),
    @UniqueConstraint(name="uq_chat_attachment_claim",columnNames="attachment_id")})
public class ChatMessage {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long conversationId;
    private long messageSequence;
    private Long senderId;
    @Column(columnDefinition="char(36)")
    private String clientMessageId;
    private String messageType;
    @Column(columnDefinition = "TEXT")
    private String body;
    private Long attachmentId;
    private Long sharedPostId;
    private Long storyId;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant createdAt;

    public Long getId() { return id; }
    public void setId(Long value) { this.id = value; }
    public Long getConversationId() { return conversationId; }
    public void setConversationId(Long value) { this.conversationId = value; }
    public long getMessageSequence() { return messageSequence; }
    public void setMessageSequence(long value) { this.messageSequence = value; }
    public Long getSenderId() { return senderId; }
    public void setSenderId(Long value) { this.senderId = value; }
    public String getClientMessageId() { return clientMessageId; }
    public void setClientMessageId(String value) { this.clientMessageId = value; }
    public String getMessageType() { return messageType; }
    public void setMessageType(String value) { this.messageType = value; }
    public String getBody() { return body; }
    public void setBody(String value) { this.body = value; }
    public Long getAttachmentId() { return attachmentId; }
    public void setAttachmentId(Long value) { this.attachmentId = value; }
    public Long getSharedPostId() { return sharedPostId; }
    public void setSharedPostId(Long value) { this.sharedPostId = value; }
    public Long getStoryId() { return storyId; }
    public void setStoryId(Long value) { this.storyId = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }

}

