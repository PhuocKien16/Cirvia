package vn.cirvia.auth.registration;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import java.util.Optional;

public interface RegistrationRateRepository extends JpaRepository<RegistrationRateBucket, String> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select b from RegistrationRateBucket b where b.key = :key")
    Optional<RegistrationRateBucket> findLocked(@Param("key") String key);
}
