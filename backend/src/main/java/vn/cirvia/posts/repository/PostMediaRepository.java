package vn.cirvia.posts.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import vn.cirvia.posts.entity.PostMedia;
import java.util.Collection;
import java.util.List;

public interface PostMediaRepository extends JpaRepository<PostMedia, Long> {
    List<PostMedia> findByPostIdOrderBySortOrderAsc(Long postId);
    List<PostMedia> findByPostIdInOrderByPostIdAscSortOrderAsc(Collection<Long> postIds);
    boolean existsByUrl(String url);
}
