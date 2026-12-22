package vn.cirvia.users.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.Lock;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import vn.cirvia.users.dto.UserSearchDto;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserStatus;

import java.util.Optional;

@Repository
public interface UserRepository extends JpaRepository<User, Long> {
    boolean existsByAvatarId(String url);
    boolean existsByAvatarIdAndStatus(String url,UserStatus status);
    Optional<User> findByEmail(String email);
    boolean existsByEmail(String email);

    Optional<User> findByIdAndStatus(Long id, UserStatus status);

    long countByStatus(UserStatus status);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from User u where u.id = :id")
    Optional<User> findLockedById(@Param("id") Long id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from User u where u.email = :email")
    Optional<User> findLockedByEmail(@Param("email") String email);

    @Query(value = """
            select new vn.cirvia.users.dto.UserSearchDto(u.id, u.displayName, u.bio, u.avatarId)
            from User u
            where u.status = :status and u.id <> :viewerId
              and lower(u.displayName) like :pattern escape '!'
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = :viewerId and b.blocked.id = u.id)
                or (b.blocked.id = :viewerId and b.blocker.id = u.id))
            order by lower(u.displayName), u.id
            """,
            countQuery = """
            select count(u) from User u
            where u.status = :status and u.id <> :viewerId
              and lower(u.displayName) like :pattern escape '!'
              and not exists (select b.id from UserBlock b where
                (b.blocker.id = :viewerId and b.blocked.id = u.id)
                or (b.blocked.id = :viewerId and b.blocker.id = u.id))
            """)
    Page<UserSearchDto> searchPublicUsers(@Param("pattern") String pattern,
                                         @Param("viewerId") Long viewerId,
                                         @Param("status") UserStatus status,
                                         Pageable pageable);
}

