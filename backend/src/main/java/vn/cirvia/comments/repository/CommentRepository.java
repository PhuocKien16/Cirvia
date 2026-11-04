package vn.cirvia.comments.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.posts.entity.PostVisibility;

import java.util.List;

@Repository
public interface CommentRepository extends JpaRepository<Comment, Long> {

    List<Comment> findByPostIdAndVisibilityOrderByCreatedAtAsc(Long postId, PostVisibility visibility);

    long countByPostIdAndVisibility(Long postId, PostVisibility visibility);
}

