package vn.cirvia.comments.service;

import org.springframework.stereotype.Service;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.dto.CommentResponseDto;
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.service.UserLockService;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.moderation.ModerationTrigger;
import vn.cirvia.moderation.ModerationAnalysis.TargetType;

import java.time.Instant;
import java.util.List;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Map;
import java.util.stream.Collectors;

@Service
public class CommentService {

    @jakarta.persistence.PersistenceContext
    private jakarta.persistence.EntityManager entityManager;

    private final CommentRepository commentRepository;
    private final PostRepository postRepository;
    private final UserLockService users;
    private final BlockPolicyService blocks;
    private final ModerationTrigger moderation;
    private final vn.cirvia.likes.service.ReactionSummaryService reactions;
    private final vn.cirvia.posts.service.PostReactionAccessService reactionAccess;
    private final org.springframework.context.ApplicationEventPublisher events;

    public CommentService(CommentRepository commentRepository,
                          PostRepository postRepository,
                          UserLockService users, BlockPolicyService blocks, ModerationTrigger moderation,
                          vn.cirvia.likes.service.ReactionSummaryService reactions,
                          vn.cirvia.posts.service.PostReactionAccessService reactionAccess, org.springframework.context.ApplicationEventPublisher events) {
        this.commentRepository = commentRepository;
        this.postRepository = postRepository;
        this.users = users;
        this.blocks = blocks;
        this.moderation = moderation;
        this.reactions=reactions;this.reactionAccess=reactionAccess;
        this.events=events;
    }

    @Transactional(readOnly = true)
    public List<CommentResponseDto> getCommentsByPostId(Long postId,Long viewer) {
        reactionAccess.read(viewer,postId);
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .filter(row -> row.getDeletedAt() == null)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));

        // Preserve the established third-party thread/history policy. Only authorized
        // targets receive a personalized reaction summary or an interactive button.
        List<Comment> comments = commentRepository.publicThread(postId);
        var eligible=commentRepository.publicForViewer(postId,viewer).stream().map(Comment::getId).toList();
        var summaries=reactions.comments(eligible,viewer);
        Long postAuthorId = post.getAuthor().getId();

        return comments.stream()
                .map(comment -> {
                    var dto=CommentResponseDto.fromEntity(comment,postAuthorId);
                    dto.setReactionSummary(summaries.get(comment.getId()));return dto;
                })
                .collect(Collectors.toList());
    }

    @Transactional
    public CommentResponseDto createComment(Long authorId, Long postId, CreateCommentRequest request) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .filter(row -> row.getDeletedAt() == null)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));

        List<Long> involved = new ArrayList<>(List.of(authorId, post.getAuthor().getId()));
        Comment parentComment = null;
        if (request.getParentCommentId() != null) {
            Comment target = commentRepository.findById(request.getParentCommentId())
                    .orElseThrow(() -> new ResourceNotFoundException("Bình luận cha không tồn tại"));

            if (target.getVisibility() != PostVisibility.PUBLISHED || target.getDeletedAt() != null) {
                throw new BadRequestException("Không thể trả lời bình luận không còn khả dụng.");
            }

            if (!target.getPost().getId().equals(postId)) {
                throw new BadRequestException("Bình luận cha không thuộc bài viết này");
            }

            // Enforce one-level rule: If target is already a reply, use its parent (flatten to level 1)
            parentComment = target.getParentComment() != null ? target.getParentComment() : target;
            if (parentComment.getVisibility() != PostVisibility.PUBLISHED || parentComment.getDeletedAt() != null
                    || !parentComment.getPost().getId().equals(postId) || parentComment.getParentComment() != null) {
                throw new BadRequestException("Không thể trả lời bình luận không còn khả dụng.");
            }
            involved.add(target.getAuthor().getId());
            involved.add(parentComment.getAuthor().getId());
        }

        var participants = users.lockActiveUsers(involved);
        for (Long other : involved) blocks.requireInteraction(authorId, other);
        User author = participants.get(authorId);

        // Serialize replies with Admin HIDE/RESTORE and owner deletion, then re-read.
        entityManager.refresh(post, jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
        if (post.getVisibility() != PostVisibility.PUBLISHED || post.getDeletedAt() != null)
            throw new ResourceNotFoundException("Bài viết không còn khả dụng.");
        if (parentComment != null) {
            entityManager.refresh(parentComment, jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
            if (parentComment.getVisibility() != PostVisibility.PUBLISHED || parentComment.getDeletedAt() != null)
                throw new ResourceNotFoundException("Bình luận không còn khả dụng.");
            if (!request.getParentCommentId().equals(parentComment.getId())) {
                var repliedTo = commentRepository.adminLock(request.getParentCommentId()).orElseThrow(() -> new ResourceNotFoundException("Bình luận không còn khả dụng."));
                entityManager.refresh(repliedTo, jakarta.persistence.LockModeType.PESSIMISTIC_WRITE);
                if (repliedTo.getVisibility() != PostVisibility.PUBLISHED || repliedTo.getDeletedAt() != null)
                    throw new ResourceNotFoundException("Bình luận không còn khả dụng.");
            }
        }

        Comment comment = new Comment(
                post,
                author,
                request.getText().trim(),
                parentComment
        );

        Comment saved = commentRepository.save(comment);
        moderation.contentSaved(TargetType.COMMENT, saved.getId(), saved.getText());
        events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.Activity("COMMENT",saved.getId(),authorId,post.getAuthor().getId(),postId,saved.getId(),saved.getCreatedAt()));
        if(parentComment!=null&&!parentComment.getAuthor().getId().equals(post.getAuthor().getId()))events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.Activity("COMMENT",saved.getId(),authorId,parentComment.getAuthor().getId(),postId,saved.getId(),saved.getCreatedAt()));
        var result=CommentResponseDto.fromEntity(saved, post.getAuthor().getId());
        result.setReactionSummary(vn.cirvia.likes.dto.ReactionSummaryDto.EMPTY);
        return result;
    }

    @Transactional
    public void deleteComment(Long postId, Long commentId, Long requestingUserId) {
        users.lockActiveUsers(List.of(requestingUserId));
        var context = commentRepository.reactionContext(commentId)
                .orElseThrow(() -> new ResourceNotFoundException("Bình luận không tồn tại"));
        if (!context.getPostId().equals(postId)) throw new BadRequestException("Bình luận không thuộc bài viết này");
        postRepository.lockForBookmark(postId).orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));
        if (context.getRootId() != null) commentRepository.adminLock(context.getRootId());
        Comment comment = commentRepository.adminLock(commentId)
                .orElseThrow(() -> new ResourceNotFoundException("Bình luận không tồn tại"));

        if (comment.getVisibility() == PostVisibility.DELETED) {
            throw new ResourceNotFoundException("Bình luận không tồn tại hoặc đã bị xóa");
        }

        if (!comment.getPost().getId().equals(postId)) {
            throw new BadRequestException("Bình luận không thuộc bài viết này");
        }

        if (!comment.getAuthor().getId().equals(requestingUserId)) {
            throw new ForbiddenException("Bạn không có quyền xóa bình luận này");
        }

        Instant now = Instant.now();
        comment.setVisibility(PostVisibility.DELETED);
        comment.setDeletedAt(now);
        commentRepository.save(comment);

        // Soft-delete direct replies so orphaned replies do not remain visible without their parent context
        List<Comment> replies = commentRepository.findRepliesByParentIdAndVisibility(commentId, PostVisibility.PUBLISHED);
        for (Comment reply : replies) {
            reply.setVisibility(PostVisibility.DELETED);
            reply.setDeletedAt(now);
            commentRepository.save(reply);
        }
    }

    @Transactional(readOnly = true)
    public long getCommentCount(Long postId) {
        return commentRepository.countPublicComments(postId, PostVisibility.PUBLISHED);
    }

    @PreAuthorize("hasRole('ADMIN')")
    @Transactional(readOnly = true)
    public long getAdminCommentCount(Long postId) {
        return commentRepository.countByPostIdAndVisibility(postId, PostVisibility.PUBLISHED);
    }

    @Transactional(readOnly = true)
    public Map<Long, Long> getCommentCounts(Collection<Long> postIds) {
        if (postIds.isEmpty()) return Map.of();
        return commentRepository.countPublicForPosts(postIds, PostVisibility.PUBLISHED).stream()
                .collect(Collectors.toMap(row -> row.getPostId(), row -> row.getTotal()));
    }

    @PreAuthorize("hasRole('ADMIN')")
    @Transactional(readOnly = true)
    public Map<Long, Long> getAdminCommentCounts(Collection<Long> postIds) {
        if (postIds.isEmpty()) return Map.of();
        return commentRepository.countForPosts(postIds, PostVisibility.PUBLISHED).stream()
                .collect(Collectors.toMap(row -> row.getPostId(), row -> row.getTotal()));
    }
}
