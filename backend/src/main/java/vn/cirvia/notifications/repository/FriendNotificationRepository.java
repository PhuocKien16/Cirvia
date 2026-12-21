package vn.cirvia.notifications.repository;

import java.time.Instant;
import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import vn.cirvia.notifications.entity.FriendNotification;
import vn.cirvia.notifications.entity.FriendNotification.Type;
import vn.cirvia.users.entity.UserStatus;

public interface FriendNotificationRepository extends JpaRepository<FriendNotification, Long> {
    @Query(value = """
            select n from FriendNotification n join fetch n.actor a join fetch n.friendship f
            join fetch f.requester r join fetch f.addressee d
            where n.recipient.id = :viewer and a.status = :active
            order by n.createdAt desc, n.id desc
            """, countQuery = """
            select count(n) from FriendNotification n where n.recipient.id = :viewer and n.actor.status = :active
            """)
    Page<FriendNotification> inbox(@Param("viewer") Long viewer, @Param("active") UserStatus active, Pageable pageable);

    long countByRecipientIdAndReadAtIsNullAndActorStatus(Long viewer, UserStatus active);

    @Modifying
    @Query("update FriendNotification n set n.readAt = :at where n.id = :id and n.recipient.id = :viewer and n.readAt is null")
    int markRead(@Param("viewer") Long viewer, @Param("id") Long id, @Param("at") Instant at);
    boolean existsByIdAndRecipientId(Long id, Long viewer);

    @Modifying
    @Query("""
            update FriendNotification n set n.readAt = :at
            where n.friendship.id = :request and n.requestVersion = :version and n.type = :type and n.readAt is null
            """)
    int resolveRequest(@Param("request") Long request, @Param("version") Long version,
                       @Param("type") Type type, @Param("at") Instant at);
}
