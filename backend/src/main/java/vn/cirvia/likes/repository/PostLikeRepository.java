package vn.cirvia.likes.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import java.util.Collection;
import java.util.List;
import vn.cirvia.likes.entity.PostLike;
import vn.cirvia.likes.entity.PostLikeId;

@Repository
public interface PostLikeRepository extends JpaRepository<PostLike, PostLikeId> {

    long countByIdPostId(Long postId);

    boolean existsByIdUserIdAndIdPostId(Long userId, Long postId);

    @Query("""
            select l.id.postId as postId, count(l) as total,
                   sum(case when l.id.userId = :viewer then 1 else 0 end) as viewerLikes
            from PostLike l where l.id.postId in :postIds group by l.id.postId
            """)
    List<PostLikeSummary> summarize(@Param("postIds") Collection<Long> postIds,
                                    @Param("viewer") Long viewer);
}

