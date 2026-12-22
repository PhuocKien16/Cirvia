package vn.cirvia.comments.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.posts.entity.PostVisibility;

import java.util.List;
import java.util.Collection;

@Repository
public interface CommentRepository extends JpaRepository<Comment, Long> {
    interface ReactionContext { Long getPostId(); Long getAuthorId(); Long getRootId(); Long getRootAuthorId(); }
    @Query("select c.post.id as postId,c.author.id as authorId,root.id as rootId,ra.id as rootAuthorId from Comment c left join c.parentComment root left join root.author ra where c.id=:id")
    java.util.Optional<ReactionContext> reactionContext(@Param("id") long id);

    String VIEWER_FROM = """
            from Comment c join fetch c.author a join fetch c.post p
            left join fetch c.parentComment root left join root.author ra
            where p.id=:postId and p.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED and p.deletedAt is null
              and c.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED and c.deletedAt is null
              and a.status=vn.cirvia.users.entity.UserStatus.ACTIVE
              and (root is null or (root.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED
                   and root.deletedAt is null and root.post.id=p.id and root.parentComment is null
                   and ra.status=vn.cirvia.users.entity.UserStatus.ACTIVE))
              and not exists (select b.id from UserBlock b where
                  (b.blocker.id=:viewer and (b.blocked.id=a.id or b.blocked.id=ra.id))
                  or (b.blocked.id=:viewer and (b.blocker.id=a.id or b.blocker.id=ra.id)))
            """;
    @Query("select c " + VIEWER_FROM + " order by c.createdAt asc,c.id asc")
    List<Comment> publicForViewer(@Param("postId") long postId,@Param("viewer") long viewer);
    @Query("select c " + VIEWER_FROM + " and c.id=:id")
    java.util.Optional<Comment> publicReactionTarget(@Param("postId") long postId,@Param("id") long id,@Param("viewer") long viewer);
    @Query("""
            select c from Comment c join fetch c.author join fetch c.post p left join fetch c.parentComment root
            where p.id=:postId and p.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED and p.deletedAt is null
              and c.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED and c.deletedAt is null
              and (root is null or (root.visibility=vn.cirvia.posts.entity.PostVisibility.PUBLISHED
                   and root.deletedAt is null and root.post.id=p.id and root.parentComment is null))
            order by c.createdAt asc,c.id asc
            """)
    List<Comment> publicThread(@Param("postId") long postId);

    @Query(value = """
            select c from Comment c join fetch c.author a join fetch c.post p
            left join fetch c.parentComment
            where (:postId is null or p.id=:postId) and (:visibility is null or c.visibility=:visibility)
              and (lower(c.text) like :pattern escape '!' or lower(a.displayName) like :pattern escape '!')
            """, countQuery = """
            select count(c) from Comment c join c.author a
            where (:postId is null or c.post.id=:postId) and (:visibility is null or c.visibility=:visibility)
              and (lower(c.text) like :pattern escape '!' or lower(a.displayName) like :pattern escape '!')
            """)
    org.springframework.data.domain.Page<Comment> adminPage(@Param("pattern") String pattern,
            @Param("visibility") PostVisibility visibility, @Param("postId") Long postId,
            org.springframework.data.domain.Pageable pageable);

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Comment c join fetch c.post where c.id=:id")
    java.util.Optional<Comment> adminLock(@Param("id") Long id);

    String PUBLIC_FROM = """
            from Comment c join c.post p left join c.parentComment root
            where c.visibility=:visibility and c.deletedAt is null
              and p.visibility=:visibility and p.deletedAt is null
              and (c.parentComment is null or (root.visibility=:visibility and root.deletedAt is null
                   and root.post.id=p.id and root.parentComment is null))
            """;

    @Query("select c " + PUBLIC_FROM + " and p.id=:postId order by c.createdAt asc, c.id asc")
    List<Comment> findByPostIdAndVisibilityOrderByCreatedAtAsc(@Param("postId") Long postId,
                                                            @Param("visibility") PostVisibility visibility);

    @Query("select count(c) " + PUBLIC_FROM + " and p.id=:postId")
    long countPublicComments(@Param("postId") Long postId, @Param("visibility") PostVisibility visibility);

    @Query("select p.id as postId, count(c) as total " + PUBLIC_FROM + " and p.id in :postIds group by p.id")
    List<PostCommentCount> countPublicForPosts(@Param("postIds") Collection<Long> postIds,
                                              @Param("visibility") PostVisibility visibility);

    long countByPostIdAndVisibility(Long postId, PostVisibility visibility);

    long countByVisibility(PostVisibility visibility);

    @Query("""
            select c.post.id as postId, count(c) as total from Comment c
            where c.post.id in :postIds and c.visibility = :visibility group by c.post.id
            """)
    List<PostCommentCount> countForPosts(@Param("postIds") Collection<Long> postIds,
                                       @Param("visibility") PostVisibility visibility);

    @Query("SELECT c FROM Comment c WHERE c.parentComment.id = :parentId AND c.visibility = :visibility")
    List<Comment> findRepliesByParentIdAndVisibility(@Param("parentId") Long parentId, @Param("visibility") PostVisibility visibility);
}

