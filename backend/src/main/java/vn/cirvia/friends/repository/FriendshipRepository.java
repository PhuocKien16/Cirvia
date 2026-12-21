package vn.cirvia.friends.repository;

import jakarta.persistence.LockModeType;
import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import vn.cirvia.friends.entity.*;
import vn.cirvia.friends.dto.FriendDto;
import vn.cirvia.users.entity.UserStatus;
import java.util.Optional;

public interface FriendshipRepository extends JpaRepository<Friendship, Long> {
    Optional<Friendship> findByUserLowIdAndUserHighId(Long low, Long high);
    boolean existsByUserLowIdAndUserHighIdAndStatus(Long low, Long high, FriendshipStatus status);

    @Query("""
        select case when f.userLowId=:viewer then f.userHighId else f.userLowId end from Friendship f
        where f.status=vn.cirvia.friends.entity.FriendshipStatus.ACCEPTED
        and ((f.userLowId=:viewer and f.userHighId in :targets) or (f.userHighId=:viewer and f.userLowId in :targets))
        """)
    java.util.List<Long> acceptedTargets(Long viewer, java.util.Collection<Long> targets);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select f from Friendship f where f.userLowId = :low and f.userHighId = :high")
    Optional<Friendship> findLockedPair(@Param("low") Long low, @Param("high") Long high);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select f from Friendship f where f.id = :id")
    Optional<Friendship> findLockedById(@Param("id") Long id);

    interface Participants {
        Long getRequesterId();
        Long getAddresseeId();
    }
    @Query("select f.requester.id as requesterId, f.addressee.id as addresseeId from Friendship f where f.id = :id")
    Optional<Participants> findParticipants(@Param("id") Long id);

    @Query(value = """
            select f from Friendship f join fetch f.requester r join fetch f.addressee a
            where f.status = :pending and r.status = :active and a.status = :active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = r.id and b.blocked.id = a.id)
                or (b.blocker.id = a.id and b.blocked.id = r.id))
              and ((:incoming = true and a.id = :viewer) or (:incoming = false and r.id = :viewer))
            order by f.updatedAt desc, f.id desc
            """, countQuery = """
            select count(f) from Friendship f join f.requester r join f.addressee a
            where f.status = :pending and r.status = :active and a.status = :active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = r.id and b.blocked.id = a.id)
                or (b.blocker.id = a.id and b.blocked.id = r.id))
              and ((:incoming = true and a.id = :viewer) or (:incoming = false and r.id = :viewer))
            """)
    Page<Friendship> findPending(@Param("viewer") Long viewer, @Param("incoming") boolean incoming,
                                 @Param("pending") FriendshipStatus pending, @Param("active") UserStatus active,
                                 Pageable pageable);

    @Query(value = """
            select new vn.cirvia.friends.dto.FriendDto(
              case when r.id = :viewer then a.id else r.id end,
              case when r.id = :viewer then a.displayName else r.displayName end,
              case when r.id = :viewer then a.bio else r.bio end,
              case when r.id = :viewer then a.avatarId else r.avatarId end,
              f.respondedAt, f.version)
            from Friendship f join f.requester r join f.addressee a
            where f.status = :accepted and r.status = :active and a.status = :active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = :audience and b.blocked.id = case when r.id = :viewer then a.id else r.id end)
                or (b.blocked.id = :audience and b.blocker.id = case when r.id = :viewer then a.id else r.id end))
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = r.id and b.blocked.id = a.id)
                or (b.blocker.id = a.id and b.blocked.id = r.id))
              and ((r.id = :viewer and lower(a.displayName) like :pattern escape '!')
                or (a.id = :viewer and lower(r.displayName) like :pattern escape '!'))
            order by f.respondedAt desc, f.id desc
            """, countQuery = """
            select count(f) from Friendship f join f.requester r join f.addressee a
            where f.status = :accepted and r.status = :active and a.status = :active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = :audience and b.blocked.id = case when r.id = :viewer then a.id else r.id end)
                or (b.blocked.id = :audience and b.blocker.id = case when r.id = :viewer then a.id else r.id end))
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = r.id and b.blocked.id = a.id)
                or (b.blocker.id = a.id and b.blocked.id = r.id))
              and ((r.id = :viewer and lower(a.displayName) like :pattern escape '!')
                or (a.id = :viewer and lower(r.displayName) like :pattern escape '!'))
            """)
    Page<FriendDto> findAccepted(@Param("viewer") Long viewer, @Param("audience") Long audience, @Param("pattern") String pattern,
                                 @Param("accepted") FriendshipStatus accepted, @Param("active") UserStatus active,
                                 Pageable pageable);

    @Query("""
            select count(f) from Friendship f join f.requester r join f.addressee a
            where f.status = :accepted and r.status = :active and a.status = :active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = :audience and b.blocked.id = case when r.id = :viewer then a.id else r.id end)
                or (b.blocked.id = :audience and b.blocker.id = case when r.id = :viewer then a.id else r.id end))
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = r.id and b.blocked.id = a.id)
                or (b.blocker.id = a.id and b.blocked.id = r.id))
              and (r.id = :viewer or a.id = :viewer)
            """)
    long countAccepted(@Param("viewer") Long viewer, @Param("audience") Long audience, @Param("accepted") FriendshipStatus accepted,
                       @Param("active") UserStatus active);
}
