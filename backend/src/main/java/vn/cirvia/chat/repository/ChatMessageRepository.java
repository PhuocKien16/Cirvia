package vn.cirvia.chat.repository;

import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.chat.entity.ChatMessage;

public interface ChatMessageRepository extends JpaRepository<ChatMessage, Long> {
    interface PushMetadata { Long getSenderId(); long getSequence(); }
    @Query("select m.senderId as senderId,m.messageSequence as sequence from ChatMessage m where m.id=:id and m.conversationId=:conversation")
    Optional<PushMetadata> pushMetadata(long id,long conversation);
    @Query("select m from ChatMessage m where m.conversationId=:conversation and m.id in :ids and m.messageType='STORY_REPLY'")
    List<ChatMessage> storyReplies(long conversation,Collection<Long> ids);
    @Modifying @Query("update ChatMessage m set m.storyId=null where m.storyId=:story and m.messageType='STORY_REPLY'")
    void releaseStory(long story);
    @Query("select m from ChatMessage m where m.conversationId=:conversation and m.id in :ids and m.messageType='SHARED_POST'")
    List<ChatMessage> sharedPosts(long conversation, Collection<Long> ids);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<ChatMessage> findByConversationIdAndSenderIdAndClientMessageId(long conversation, long sender, String key);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<ChatMessage> findByIdAndConversationId(long id, long conversation);
    Optional<ChatMessage> findByConversationIdAndMessageSequence(long conversation, long sequence);
    @Query("select m from ChatMessage m where m.id=:id and m.conversationId=:conversation")
    Optional<ChatMessage> findForRealtime(long id,long conversation);
    @Query("""
        select m from ChatMessage m where m.conversationId=:conversation
        and (:before is null or m.messageSequence<:before) order by m.messageSequence desc
        """)
    List<ChatMessage> history(long conversation, Long before, Pageable pageable);
    @Query("""
        select m from ChatMessage m join ChatConversation c on m.conversationId=c.id
        and m.messageSequence=c.lastMessageSequence where c.id in :ids
        """)
    List<ChatMessage> latest(Collection<Long> ids);
    interface Unread { Long getConversationId(); long getUnreadCount(); }
    @Query("""
        select m.conversationId as conversationId,count(m) as unreadCount from ChatMessage m
        join ChatParticipant p on p.conversationId=m.conversationId and p.userId=:viewer
        where m.conversationId in :ids and m.senderId<>:viewer and m.messageSequence>p.lastReadSequence
        group by m.conversationId
        """)
    List<Unread> unread(long viewer, Collection<Long> ids);
    long countByConversationIdAndSenderIdNotAndMessageSequenceGreaterThan(long conversation, long viewer, long sequence);
    boolean existsByAttachmentId(long id);
}
