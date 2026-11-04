package vn.cirvia.likes.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.likes.entity.PostLike;
import vn.cirvia.likes.entity.PostLikeId;
import vn.cirvia.likes.repository.PostLikeRepository;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;

@Service
public class LikeService {

    private final PostLikeRepository postLikeRepository;
    private final PostRepository postRepository;
    private final UserRepository userRepository;

    public LikeService(PostLikeRepository postLikeRepository,
                       PostRepository postRepository,
                       UserRepository userRepository) {
        this.postLikeRepository = postLikeRepository;
        this.postRepository = postRepository;
        this.userRepository = userRepository;
    }

    @Transactional
    public void likePost(Long userId, Long postId) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị ẩn"));

        if (!postLikeRepository.existsByIdUserIdAndIdPostId(userId, postId)) {
            User user = userRepository.findById(userId)
                    .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));
            PostLike like = new PostLike(user, post);
            postLikeRepository.save(like);
        }
    }

    @Transactional
    public void unlikePost(Long userId, Long postId) {
        PostLikeId id = new PostLikeId(userId, postId);
        if (postLikeRepository.existsById(id)) {
            postLikeRepository.deleteById(id);
        }
    }

    @Transactional(readOnly = true)
    public long getLikeCount(Long postId) {
        return postLikeRepository.countByIdPostId(postId);
    }

    @Transactional(readOnly = true)
    public boolean isPostLikedByUser(Long userId, Long postId) {
        if (userId == null) return false;
        return postLikeRepository.existsByIdUserIdAndIdPostId(userId, postId);
    }
}

