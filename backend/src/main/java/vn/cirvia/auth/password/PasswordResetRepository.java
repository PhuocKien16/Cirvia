package vn.cirvia.auth.password;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

public interface PasswordResetRepository extends JpaRepository<PasswordResetRequest, String> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from PasswordResetRequest r where r.emailKey = :key")
    Optional<PasswordResetRequest> findEmailLocked(@Param("key") String key);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from PasswordResetRequest r where r.id = :id")
    Optional<PasswordResetRequest> findLocked(@Param("id") String id);

    @Query("select r.emailKey from PasswordResetRequest r where r.id = :id")
    Optional<String> emailKeyForId(@Param("id") String id);

    @Query("select r.userId from PasswordResetRequest r where r.grantHmac = :hash")
    Optional<Long> userForGrant(@Param("hash") String hash);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from PasswordResetRequest r where r.grantHmac = :hash")
    Optional<PasswordResetRequest> findGrantLocked(@Param("hash") String hash);

    @Query("select r.id from PasswordResetRequest r where r.sendPending = true order by r.createdAt")
    List<String> pendingDeliveryIds(Pageable page);

    @Modifying(flushAutomatically = true)
    @Query("delete from PasswordResetRequest r where r.userId = :userId")
    int deleteForUser(@Param("userId") Long userId);
}
