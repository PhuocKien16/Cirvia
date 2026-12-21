package vn.cirvia.chat.repository;

import java.time.Instant;
import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.chat.entity.ChatAttachment;

public interface ChatAttachmentRepository extends JpaRepository<ChatAttachment, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from ChatAttachment a where a.id=:id and a.conversationId=:conversation")
    Optional<ChatAttachment> lock(long id, long conversation);
    Optional<ChatAttachment> findByIdAndConversationId(long id, long conversation);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<ChatAttachment> findByConversationIdAndUploaderIdAndClientUploadId(long conversation, long uploader, String key);
    long countByUploaderIdAndUploadStatusInAndExpiresAtAfter(long uploader, Collection<String> statuses, Instant now);
    @Query("""
        select a.id from ChatAttachment a where a.uploadStatus<>'ATTACHED' and a.expiresAt<:now
        and (a.uploadStatus<>'EXPIRED' or a.storageKey is not null)
        and (a.uploadLeaseUntil is null or a.uploadLeaseUntil<:now) order by a.id
        """)
    List<Long> expired(Instant now, Pageable pageable);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from ChatAttachment a where a.id=:id")
    Optional<ChatAttachment> lockById(long id);
}
