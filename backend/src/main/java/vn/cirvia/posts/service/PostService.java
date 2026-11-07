package vn.cirvia.posts.service;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.service.CommentService;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.likes.service.LikeService;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.dto.PostResponseDto;
import vn.cirvia.posts.dto.UpdatePostRequest;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;

import java.time.Instant;

@Service
public class PostService {

    private final PostRepository postRepository;
    private final UserRepository userRepository;
    private final LikeService likeService;
    private final CommentService commentService;

    public PostService(PostRepository postRepository,
                       UserRepository userRepository,
                       LikeService likeService,
                       CommentService commentService) {
        this.postRepository = postRepository;
        this.userRepository = userRepository;
        this.likeService = likeService;
        this.commentService = commentService;
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getFeed(Long currentUserId, Pageable pageable) {
        Page<Post> posts = postRepository.findByVisibilityOrderByCreatedAtDesc(PostVisibility.PUBLISHED, pageable);
        return posts.map(post -> mapToDto(post, currentUserId));
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getUserPosts(Long targetUserId, Long currentUserId, Pageable pageable) {
        Page<Post> posts = postRepository.findByAuthorIdAndVisibilityOrderByCreatedAtDesc(
                targetUserId, PostVisibility.PUBLISHED, pageable);
        return posts.map(post -> mapToDto(post, currentUserId));
    }

    @Transactional(readOnly = true)
    public PostResponseDto getPostById(Long id, Long currentUserId) {
        Post post = postRepository.findByIdAndVisibility(id, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị ẩn"));
        return mapToDto(post, currentUserId);
    }

    @Transactional
    public PostResponseDto createPost(Long authorId, CreatePostRequest request) {
        User author = userRepository.findById(authorId)
                .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));

        Post post = new Post(
                author,
                request.getText().trim(),
                request.getImageUrl() != null && !request.getImageUrl().isBlank() ? request.getImageUrl().trim() : null,
                request.getLocationName() != null && !request.getLocationName().isBlank() ? request.getLocationName().trim() : null
        );

        Post saved = postRepository.save(post);
        return mapToDto(saved, authorId);
    }

    @Transactional
    public PostResponseDto updatePost(Long postId, Long requestingUserId, UpdatePostRequest request) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị ẩn"));

        if (!post.getAuthor().getId().equals(requestingUserId)) {
            throw new ForbiddenException("Bạn không có quyền chỉnh sửa bài viết này");
        }

        post.setText(request.getText().trim());

        if (request.isRemoveImage()) {
            post.setImageUrl(null);
        } else if (request.getImageUrl() != null && !request.getImageUrl().isBlank()) {
            post.setImageUrl(request.getImageUrl().trim());
        }

        if (request.getLocationName() != null) {
            String trimmedLocation = request.getLocationName().trim();
            post.setLocationName(trimmedLocation.isEmpty() ? null : trimmedLocation);
        }

        Post saved = postRepository.save(post);
        return mapToDto(saved, requestingUserId);
    }

    @Transactional
    public void deletePost(Long postId, Long requestingUserId) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị xóa"));

        if (!post.getAuthor().getId().equals(requestingUserId)) {
            throw new ForbiddenException("Bạn không có quyền xóa bài viết này");
        }

        post.setVisibility(PostVisibility.DELETED);
        post.setDeletedAt(Instant.now());
        postRepository.save(post);
    }

    @Transactional(readOnly = true)
    public long getUserPostCount(Long userId) {
        return postRepository.countByAuthorIdAndVisibility(userId, PostVisibility.PUBLISHED);
    }

    private PostResponseDto mapToDto(Post post, Long currentUserId) {
        long likeCount = likeService.getLikeCount(post.getId());
        long commentCount = commentService.getCommentCount(post.getId());
        boolean isLiked = likeService.isPostLikedByUser(currentUserId, post.getId());
        return PostResponseDto.fromEntity(post, likeCount, commentCount, isLiked);
    }
}
