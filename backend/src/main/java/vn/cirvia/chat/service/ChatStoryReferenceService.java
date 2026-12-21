package vn.cirvia.chat.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.chat.repository.ChatMessageRepository;

/** Cleanup releases only Story pointers, retaining private message text/type/history. */
@Service
public class ChatStoryReferenceService {
    private final ChatMessageRepository messages;
    public ChatStoryReferenceService(ChatMessageRepository messages) { this.messages=messages; }
    @Transactional(propagation=Propagation.MANDATORY)
    public void release(long story) { messages.releaseStory(story); }
}
