package vn.cirvia.stories.repository;

import java.time.Instant;
import java.util.*;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.stories.entity.Story;

public interface StoryRepository extends JpaRepository<Story,Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from Story s where s.id=:id") Optional<Story> lock(long id);
    @Query("select s.authorId from Story s where s.id=:id") Optional<Long> author(long id);
    Optional<Story> findByAuthorIdAndClientStoryId(long author,String key);
    long countByAuthorIdAndDeletedAtIsNullAndExpiresAtAfter(long author,Instant now);
    @Query("select s from Story s where s.authorId in :authors and s.deletedAt is null and s.expiresAt>:now order by s.createdAt,s.id")
    List<Story> active(Collection<Long> authors,Instant now);
    interface Candidate { Long getAuthorId(); Long getLastId(); Instant getLastAt(); }
    @Query("""
        select s.authorId as authorId,max(s.id) as lastId,max(s.createdAt) as lastAt from Story s
        where s.authorId<>:viewer and s.deletedAt is null and s.expiresAt>:now
        group by s.authorId having (:beforeAt is null or max(s.createdAt)<:beforeAt
            or (max(s.createdAt)=:beforeAt and max(s.id)<:beforeId))
        order by max(s.createdAt) desc,max(s.id) desc
        """)
    List<Candidate> candidates(long viewer,Instant now,Instant beforeAt,Long beforeId,Pageable page);
    @Query("select s.id from Story s join StoryUpload u on u.id=s.uploadId where (s.expiresAt<=:now or s.deletedAt is not null) and (u.storageKey is not null or coalesce(s.deletedAt,s.expiresAt)<=:cutoff) order by s.id")
    List<Long> cleanupCandidates(Instant now,Instant cutoff,Pageable page);
}
