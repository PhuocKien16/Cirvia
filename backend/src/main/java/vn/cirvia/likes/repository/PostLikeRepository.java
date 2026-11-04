package vn.cirvia.likes.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import vn.cirvia.likes.entity.PostLike;
import vn.cirvia.likes.entity.PostLikeId;

@Repository
public interface PostLikeRepository extends JpaRepository<PostLike, PostLikeId> {

    long countByIdPostId(Long postId);

    boolean existsByIdUserIdAndIdPostId(Long userId, Long postId);
}

