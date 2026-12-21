package vn.cirvia.stories.repository;

import java.time.Instant;
import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.stories.entity.StoryUpload;

public interface StoryUploadRepository extends JpaRepository<StoryUpload,Long> {
    Optional<StoryUpload> findByUploaderIdAndClientUploadId(long uploader,String key);
    long countByUploaderIdAndCreatedAtAfter(long uploader,Instant at);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from StoryUpload u where u.id=:id")
    Optional<StoryUpload> lock(long id);
    @Query("select u.id from StoryUpload u where u.uploadStatus<>'ATTACHED' and u.expiresAt<=:now and (u.uploadLeaseUntil is null or u.uploadLeaseUntil<=:now) and not exists(select s.id from Story s where s.uploadId=u.id) and (u.storageKey is not null or u.createdAt<=:cutoff) order by u.id")
    List<Long> expired(Instant now,Instant cutoff,Pageable page);
}
