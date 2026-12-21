package vn.cirvia.chat.event;

import java.time.Instant;

/** Internal IDs only. Published inside the transaction, consumed exclusively AFTER_COMMIT. */
public record ChatChange(Kind kind,long conversationId,long actorId,long lowId,long highId,
                         Long messageId,long sequence,Instant occurredAt) {
    public enum Kind { MESSAGE_CREATED,MESSAGE_READ,CONVERSATION_UPDATED }
    public String eventId() { return kind.name()+":"+conversationId+":"+actorId+":"+sequence; }
}
