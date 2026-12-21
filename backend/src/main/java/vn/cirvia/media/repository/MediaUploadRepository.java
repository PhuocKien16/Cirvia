package vn.cirvia.media.repository;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import vn.cirvia.media.entity.MediaUpload;
import java.util.Optional;
import java.util.List;
import java.time.Instant;
import org.springframework.data.domain.Pageable;

public interface MediaUploadRepository extends JpaRepository<MediaUpload, Long> {
    Optional<MediaUpload> findByUrl(String url);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from MediaUpload u where u.url=:url")
    Optional<MediaUpload> lockUrl(@Param("url") String url);

    @Query("""
            select u from MediaUpload u where u.ownerId=:owner and u.createdAt<:before
              and not exists (select p.id from Post p where p.imageUrl=u.url)
              and not exists (select m.id from PostMedia m where m.url=u.url)
              and not exists (select a.id from User a where a.avatarId=u.url)
            order by u.id
            """)
    List<MediaUpload> unusedBefore(@Param("owner") Long owner, @Param("before") Instant before, Pageable page);
}
