package vn.cirvia.chat.repository;

import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.chat.entity.ChatConversation;

public interface ChatConversationRepository extends JpaRepository<ChatConversation, Long> {
    interface Pair { Long getUserLowId(); Long getUserHighId(); }
    @Query("select c.userLowId as userLowId, c.userHighId as userHighId from ChatConversation c where c.id=:id")
    Optional<Pair> pair(long id);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from ChatConversation c where c.id=:id")
    Optional<ChatConversation> lock(long id);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from ChatConversation c where c.userLowId=:low and c.userHighId=:high")
    Optional<ChatConversation> lockPair(long low, long high);
    @Query(value="""
        select c from ChatConversation c join ChatParticipant p on p.conversationId=c.id
        where p.userId=:viewer order by p.lastActivityAt desc,c.id desc
        """, countQuery="select count(p) from ChatParticipant p where p.userId=:viewer")
    Page<ChatConversation> inbox(long viewer, Pageable pageable);
}
