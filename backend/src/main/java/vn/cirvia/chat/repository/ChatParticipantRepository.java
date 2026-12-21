package vn.cirvia.chat.repository;

import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.chat.entity.ChatParticipant;

public interface ChatParticipantRepository extends JpaRepository<ChatParticipant, ChatParticipant.Key> {
    List<ChatParticipant> findByConversationIdIn(Collection<Long> ids);
    Optional<ChatParticipant> findByConversationIdAndUserId(long conversation, long user);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from ChatParticipant p where p.conversationId=:conversation and p.userId=:user")
    Optional<ChatParticipant> lockMember(long conversation, long user);
    @Modifying
    @Query("update ChatParticipant p set p.lastActivityAt=:at where p.conversationId=:conversation")
    void activity(long conversation, java.time.Instant at);
}
