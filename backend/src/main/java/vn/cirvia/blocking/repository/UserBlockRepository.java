package vn.cirvia.blocking.repository;

import java.util.Optional;
import java.util.List;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import vn.cirvia.blocking.entity.UserBlock;
import vn.cirvia.blocking.dto.BlockedUserDto;

public interface UserBlockRepository extends JpaRepository<UserBlock, Long> {
    @Query("""
            select case when b.blocker.id=:viewer then b.blocked.id else b.blocker.id end from UserBlock b where
              (b.blocker.id=:viewer and b.blocked.id in :ids) or (b.blocked.id=:viewer and b.blocker.id in :ids)
            """)
    List<Long> blockedUsers(@Param("viewer") Long viewer, @Param("ids") java.util.Collection<Long> ids);
    boolean existsByBlockerIdAndBlockedId(Long blocker, Long blocked);
    Optional<UserBlock> findByBlockerIdAndBlockedId(Long blocker, Long blocked);

    @Query("""
            select count(b) from UserBlock b where
            (b.blocker.id = :a and b.blocked.id = :c) or (b.blocker.id = :c and b.blocked.id = :a)
            """)
    long countBetween(@Param("a") Long a, @Param("c") Long c);

    // Current read after ordered User locks: a prior post/comment read may have established an older MySQL RR snapshot.
    @Lock(LockModeType.PESSIMISTIC_READ)
    @Query("""
            select b from UserBlock b where
            (b.blocker.id = :a and b.blocked.id = :c) or (b.blocker.id = :c and b.blocked.id = :a)
            """)
    List<UserBlock> currentBetween(@Param("a") Long a, @Param("c") Long c);

    @Query(value = """
            select new vn.cirvia.blocking.dto.BlockedUserDto(u.id, u.displayName, u.avatarId, b.createdAt)
            from UserBlock b join b.blocked u where b.blocker.id = :viewer
            order by b.createdAt desc, b.id desc
            """, countQuery = "select count(b) from UserBlock b where b.blocker.id = :viewer")
    Page<BlockedUserDto> blockedUsers(@Param("viewer") Long viewer, Pageable pageable);
}
