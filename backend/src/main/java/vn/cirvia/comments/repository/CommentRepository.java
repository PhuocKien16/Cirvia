package vn.cirvia.comments.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.posts.entity.PostVisibility;

import java.util.List;

@Repository
public interface CommentRepository extends JpaRepository<Comment, Long> {

    List<Comment> findByPostIdAndVisibilityOrderByCreatedAtAsc(Long postId, PostVisibility visibility);

    long countByPostIdAndVisibility(Long postId, PostVisibility visibility);

    @Query("SELECT c FROM Comment c WHERE c.parentComment.id = :parentId AND c.visibility = :visibility")
    List<Comment> findRepliesByParentIdAndVisibility(@Param("parentId") Long parentId, @Param("visibility") PostVisibility visibility);
}

