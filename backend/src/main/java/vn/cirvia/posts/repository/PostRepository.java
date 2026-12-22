package vn.cirvia.posts.repository;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;

import java.util.Optional;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;

@Repository
public interface PostRepository extends JpaRepository<Post, Long> {
    interface MediaReference { Long getOwnerId(); PostVisibility getVisibility(); java.time.Instant getDeletedAt(); vn.cirvia.users.entity.UserStatus getAuthorStatus(); }
    @Query("select p.author.id as ownerId,p.visibility as visibility,p.deletedAt as deletedAt,p.author.status as authorStatus from Post p where p.imageUrl=:url or exists(select m.id from PostMedia m where m.postId=p.id and m.url=:url)")
    java.util.List<MediaReference> mediaReferences(@Param("url") String url);
    @Query("""
            select p from Post p join fetch p.author a
            where p.id in :ids and p.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED
              and p.deletedAt is null and a.status=vn.cirvia.users.entity.UserStatus.ACTIVE
              and not exists (select b.id from UserBlock b where
                (b.blocker.id=:viewer and b.blocked.id=a.id) or (b.blocked.id=:viewer and b.blocker.id=a.id))
            """)
    java.util.List<Post> accessibleSharedPosts(@Param("viewer") Long viewer, @Param("ids") java.util.Collection<Long> ids);
    boolean existsByImageUrl(String url);

    @Query(value = """
            select p from Post p join fetch p.author a
            where (:visibility is null or p.visibility=:visibility)
              and (lower(p.text) like :pattern escape '!' or lower(a.displayName) like :pattern escape '!')
            """, countQuery = """
            select count(p) from Post p join p.author a
            where (:visibility is null or p.visibility=:visibility)
              and (lower(p.text) like :pattern escape '!' or lower(a.displayName) like :pattern escape '!')
            """)
    Page<Post> adminPage(@Param("pattern") String pattern, @Param("visibility") PostVisibility visibility, Pageable pageable);

    @Query("select p from Post p join fetch p.author where p.id=:id")
    Optional<Post> adminDetail(@Param("id") Long id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Post p join fetch p.author where p.id=:id and p.visibility=:visibility")
    Optional<Post> lockForEdit(@Param("id") Long id, @Param("visibility") PostVisibility visibility);

    @Query("select p.author.id from Post p where p.id=:id")
    Optional<Long> bookmarkAuthor(@Param("id") Long id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Post p join fetch p.author where p.id=:id")
    Optional<Post> lockForBookmark(@Param("id") Long id);

    @Query(value = """
            select p from Post p join fetch p.author a where p.visibility=:visibility and p.deletedAt is null
              and not exists (select b.id from UserBlock b where
                (b.blocker.id=:viewer and b.blocked.id=a.id) or (b.blocked.id=:viewer and b.blocker.id=a.id))
            """, countQuery = """
            select count(p) from Post p where p.visibility=:visibility and p.deletedAt is null
              and not exists (select b.id from UserBlock b where
                (b.blocker.id=:viewer and b.blocked.id=p.author.id) or (b.blocked.id=:viewer and b.blocker.id=p.author.id))
            """)
    Page<Post> visibleFeed(@Param("viewer") Long viewer, @Param("visibility") PostVisibility visibility, Pageable pageable);

    Page<Post> findByVisibilityOrderByCreatedAtDesc(PostVisibility visibility, Pageable pageable);

    @Query(value = """
            select p from Post p where p.author.id=:authorId and p.visibility=:visibility and p.deletedAt is null
            order by p.createdAt desc, p.id desc
            """, countQuery = """
            select count(p) from Post p where p.author.id=:authorId and p.visibility=:visibility and p.deletedAt is null
            """)
    Page<Post> findByAuthorIdAndVisibilityOrderByCreatedAtDesc(@Param("authorId") Long authorId,
            @Param("visibility") PostVisibility visibility, Pageable pageable);

    Page<Post> findByAuthorIdAndVisibilityNot(Long authorId, PostVisibility visibility, Pageable pageable);

    Optional<Post> findByIdAndVisibility(Long id, PostVisibility visibility);

    @Query("select count(p) from Post p where p.author.id=:authorId and p.visibility=:visibility and p.deletedAt is null")
    long countByAuthorIdAndVisibility(@Param("authorId") Long authorId, @Param("visibility") PostVisibility visibility);

    long countByVisibility(PostVisibility visibility);
}

