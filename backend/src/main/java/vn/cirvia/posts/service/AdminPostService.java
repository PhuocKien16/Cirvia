package vn.cirvia.posts.service;

import java.time.Instant;
import java.util.List;
import org.springframework.data.domain.Page;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.service.CommentService;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.likes.service.LikeService;
import vn.cirvia.posts.dto.PostResponseDto;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class AdminPostService {
    private final PostRepository posts;
    private final PostMediaService media;
    private final LikeService likes;
    private final CommentService comments;
    private final vn.cirvia.enforcement.service.EnforcementDeletionGuard holds;
    public AdminPostService(PostRepository posts, PostMediaService media, LikeService likes, CommentService comments,vn.cirvia.enforcement.service.EnforcementDeletionGuard holds) {
        this.posts = posts; this.media = media; this.likes = likes; this.comments = comments;
        this.holds=holds;
    }

    @Transactional(readOnly = true)
    public Page<PostResponseDto> list(String page, String size, String q, String visibility, Long viewer) {
        var query = AdminContentQuery.of(page, size, q, visibility);
        var rows = posts.adminPage(query.pattern(), query.visibility(), query.page());
        var ids = rows.map(Post::getId).getContent();
        var images = media.forPosts(ids);
        var totals = likes.getSummaries(ids, viewer);
        var replies = comments.getAdminCommentCounts(ids);
        return rows.map(post -> {
            var summary = totals.getOrDefault(post.getId(), LikeService.Summary.EMPTY);
            var dto = PostResponseDto.fromEntity(post, summary.count(), replies.getOrDefault(post.getId(), 0L), summary.liked());
            if (images.containsKey(post.getId())) dto.setMedia(images.get(post.getId()));
            return dto;
        });
    }

    @Transactional(readOnly = true)
    public PostResponseDto detail(String id, Long viewer) {
        var post = posts.adminDetail(AdminContentQuery.id(id))
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại."));
        var dto = PostResponseDto.fromEntity(post, likes.getLikeCount(post.getId()),
                comments.getAdminCommentCount(post.getId()), likes.isPostLikedByUser(viewer, post.getId()));
        var images = media.forPosts(List.of(post.getId()));
        if (images.containsKey(post.getId())) dto.setMedia(images.get(post.getId()));
        return dto;
    }

    @Transactional
    public void delete(String id) {
        var post = posts.lockForBookmark(AdminContentQuery.id(id))
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại."));
        if (post.getVisibility() != PostVisibility.DELETED) {
            holds.requireLegacyDelete(vn.cirvia.enforcement.policy.EnforcementPolicy.TargetType.POST,post.getId());
            post.setVisibility(PostVisibility.DELETED);
            post.setDeletedAt(Instant.now());
        }
        // No physical deletion, media cleanup or cascading changes to comments/likes.
    }
}
