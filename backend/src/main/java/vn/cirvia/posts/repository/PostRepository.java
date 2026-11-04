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

@Repository
public interface PostRepository extends JpaRepository<Post, Long> {

    Page<Post> findByVisibilityOrderByCreatedAtDesc(PostVisibility visibility, Pageable pageable);

    Page<Post> findByAuthorIdAndVisibilityOrderByCreatedAtDesc(Long authorId, PostVisibility visibility, Pageable pageable);

    Optional<Post> findByIdAndVisibility(Long id, PostVisibility visibility);

    long countByAuthorIdAndVisibility(Long authorId, PostVisibility visibility);
}

