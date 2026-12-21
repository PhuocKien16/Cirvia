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
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.moderation.ModerationTrigger;
import vn.cirvia.moderation.ModerationAnalysis.TargetType;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import vn.cirvia.posts.dto.BookmarkStateDto;

@Service
public class PostService {

    private final PostRepository postRepository;
    private final UserRepository userRepository;
    private final LikeService likeService;
    private final CommentService commentService;
    private final BlockPolicyService blocks;
    private final SavedPostService saves;
    private final PostMediaService media;
    private final ModerationTrigger moderation;

    public PostService(PostRepository postRepository,
                       UserRepository userRepository,
                       LikeService likeService,
                       CommentService commentService, BlockPolicyService blocks, SavedPostService saves,
                       PostMediaService media, ModerationTrigger moderation) {
        this.postRepository = postRepository;
        this.userRepository = userRepository;
        this.likeService = likeService;
        this.commentService = commentService;
        this.blocks = blocks;
        this.saves = saves;
        this.media = media;
        this.moderation = moderation;
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getFeed(Long currentUserId, Pageable pageable) {
        Page<Post> posts = postRepository.visibleFeed(currentUserId, PostVisibility.PUBLISHED, pageable);
        return mapPage(posts, currentUserId);
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getUserPosts(Long targetUserId, Long currentUserId, Pageable pageable) {
        blocks.requireProfileAccess(currentUserId, targetUserId);
        Page<Post> posts = postRepository.findByAuthorIdAndVisibilityOrderByCreatedAtDesc(
                targetUserId, PostVisibility.PUBLISHED, pageable);
        return mapPage(posts, currentUserId);
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getOwnPosts(Long currentUserId, Pageable pageable) {
        return mapPage(postRepository.findByAuthorIdAndVisibilityNot(currentUserId, PostVisibility.DELETED, pageable), currentUserId);
    }

    @Transactional(readOnly = true)
    public PostResponseDto getPostById(Long id, Long currentUserId) {
        Post post = postRepository.findByIdAndVisibility(id, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị ẩn"));
        blocks.requireProfileAccess(currentUserId, post.getAuthor().getId());
        if (post.getDeletedAt() != null) throw new ResourceNotFoundException("Bài viết không còn khả dụng.");
        return mapToDto(post, currentUserId);
    }

    @Transactional
    public PostResponseDto createPost(Long authorId, CreatePostRequest request) {
        if (request.getImageUrls() != null && request.getImageUrl() != null) {
            throw new vn.cirvia.common.exception.BadRequestException("Chỉ dùng một danh sách ảnh trong yêu cầu.");
        }
        User author = userRepository.findById(authorId)
                .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));

        Post post = new Post(
                author,
                request.getText().trim(),
                null,
                request.getLocationName() != null && !request.getLocationName().isBlank() ? request.getLocationName().trim() : null
        );

        Post saved = postRepository.save(post);
        var urls = request.getImageUrls() != null ? request.getImageUrls()
                : request.getImageUrl() == null || request.getImageUrl().isBlank()
                    ? List.<String>of() : List.of(request.getImageUrl());
        media.replace(saved, authorId, urls);
        moderation.contentSaved(TargetType.POST, saved.getId(), saved.getText());
        return mapToDto(saved, authorId);
    }

    @Transactional
    public PostResponseDto updatePost(Long postId, Long requestingUserId, UpdatePostRequest request) {
        Post post = postRepository.lockForEdit(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị ẩn"));

        if (!post.getAuthor().getId().equals(requestingUserId)) {
            throw new ForbiddenException("Bạn không có quyền chỉnh sửa bài viết này");
        }

        post.setText(request.getText().trim());

        if (request.getImageUrls() != null) {
            if (request.getImageUrl() != null || request.isRemoveImage()) {
                throw new vn.cirvia.common.exception.BadRequestException("Chỉ dùng một danh sách ảnh trong yêu cầu.");
            }
            media.replace(post, requestingUserId, request.getImageUrls());
        } else if (request.isRemoveImage() ||
                (request.getImageUrl() != null && !request.getImageUrl().isBlank())) {
            var urls = new java.util.ArrayList<>(media.currentUrls(post));
            if (request.isRemoveImage()) {
                if (!urls.isEmpty()) urls.remove(0);
            } else if (urls.isEmpty()) {
                urls.add(request.getImageUrl());
            } else {
                urls.set(0, request.getImageUrl());
            }
            media.replace(post, requestingUserId, urls);
        }

        if (request.getLocationName() != null) {
            String trimmedLocation = request.getLocationName().trim();
            post.setLocationName(trimmedLocation.isEmpty() ? null : trimmedLocation);
        }

        Post saved = postRepository.save(post);
        moderation.contentSaved(TargetType.POST, saved.getId(), saved.getText());
        return mapToDto(saved, requestingUserId);
    }

    @Transactional
    public void deletePost(Long postId, Long requestingUserId) {
        Post post = postRepository.lockForEdit(postId, PostVisibility.PUBLISHED)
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

    @Transactional(readOnly = true)
    public Page<PostResponseDto> getSavedPosts(Long viewer, int page, int size) {
        var rows = saves.visible(viewer, page, size);
        return mapPage(rows, viewer, rows.stream().collect(Collectors.toMap(Post::getId,
                post -> new BookmarkStateDto(post.getId(), true, true))));
    }

    private Page<PostResponseDto> mapPage(Page<Post> rows, Long viewer) {
        return mapPage(rows, viewer, saves.states(viewer, rows.getContent()));
    }

    private Page<PostResponseDto> mapPage(Page<Post> rows, Long viewer, Map<Long, BookmarkStateDto> states) {
        var ids = rows.stream().map(Post::getId).toList();
        var eligibleIds=rows.stream().filter(p -> states.get(p.getId()).canSave()).map(Post::getId).toList();
        var likes = likeService.getReactionSummaries(eligibleIds, viewer);
        var comments = commentService.getCommentCounts(ids);
        var images = media.forPosts(ids);
        return rows.map(post -> {
            var like = likes.getOrDefault(post.getId(), vn.cirvia.likes.dto.ReactionSummaryDto.EMPTY);
            var result = PostResponseDto.fromEntity(post, like.likeCount(),
                    comments.getOrDefault(post.getId(), 0L), like.isLiked());
            result.setReactionSummary(likes.get(post.getId()));
            if (images.containsKey(post.getId())) result.setMedia(images.get(post.getId()));
            var state = states.get(post.getId());
            result.setSaved(state.saved());
            result.setCanSave(state.canSave());
            return result;
        });
    }

    private PostResponseDto mapToDto(Post post, Long currentUserId) {
        return mapToDto(post, currentUserId, saves.states(currentUserId, List.of(post)).get(post.getId()));
    }

    private PostResponseDto mapToDto(Post post, Long currentUserId, BookmarkStateDto state) {
        var reaction = state.canSave()?likeService.getReactionSummaries(List.of(post.getId()),currentUserId).get(post.getId()):null;
        long likeCount = reaction==null?0:reaction.likeCount();
        long commentCount = commentService.getCommentCount(post.getId());
        boolean isLiked = reaction!=null && reaction.isLiked();
        var result = PostResponseDto.fromEntity(post, likeCount, commentCount, isLiked);
        result.setReactionSummary(reaction);
        var images = media.forPosts(List.of(post.getId()));
        if (images.containsKey(post.getId())) result.setMedia(images.get(post.getId()));
        result.setSaved(state.saved());
        result.setCanSave(state.canSave());
        return result;
    }
}
