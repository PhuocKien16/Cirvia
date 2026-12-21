package vn.cirvia.posts.repository;

import jakarta.persistence.LockModeType;
import java.util.*;
import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import vn.cirvia.posts.entity.*;
import vn.cirvia.users.entity.UserStatus;

public interface SavedPostRepository extends JpaRepository<SavedPost, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from SavedPost s where s.user.id=:viewer and s.post.id=:post")
    Optional<SavedPost> current(@Param("viewer") Long viewer, @Param("post") Long post);

    @Query("select s.post.id from SavedPost s where s.user.id=:viewer and s.post.id in :ids")
    Set<Long> savedIds(@Param("viewer") Long viewer, @Param("ids") Collection<Long> ids);

    @Query(value = """
            select p from SavedPost s join s.post p join fetch p.author a
            where s.user.id=:viewer and p.visibility=:published and p.deletedAt is null and a.status=:active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id=:viewer and b.blocked.id=a.id) or (b.blocked.id=:viewer and b.blocker.id=a.id))
            order by s.createdAt desc, s.id desc
            """, countQuery = """
            select count(s) from SavedPost s join s.post p join p.author a
            where s.user.id=:viewer and p.visibility=:published and p.deletedAt is null and a.status=:active
              and not exists (select b.id from UserBlock b where
                (b.blocker.id=:viewer and b.blocked.id=a.id) or (b.blocked.id=:viewer and b.blocker.id=a.id))
            """)
    Page<Post> visible(@Param("viewer") Long viewer, @Param("published") PostVisibility published,
                       @Param("active") UserStatus active, Pageable pageable);
}
