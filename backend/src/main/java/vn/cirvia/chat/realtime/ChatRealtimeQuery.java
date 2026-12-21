package vn.cirvia.chat.realtime;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.chat.dto.ChatDtos.*;
import vn.cirvia.chat.event.ChatChange;
import vn.cirvia.chat.service.ChatService;

@Service
public class ChatRealtimeQuery {
    public record Snapshot(ConversationDto conversation,MessageDto message) {}
    private final ChatService chat;
    public ChatRealtimeQuery(ChatService chat) { this.chat=chat; }
    /** Fresh persistence context: never read using the completed transaction's resources. */
    @Transactional(propagation=Propagation.REQUIRES_NEW,readOnly=true)
    public Snapshot snapshot(long viewer,ChatChange change) {
        return new Snapshot(chat.detail(viewer,change.conversationId()),change.kind()==ChatChange.Kind.MESSAGE_CREATED
                ?chat.realtimeMessage(viewer,change.conversationId(),change.messageId()):null);
    }
}
