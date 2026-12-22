package vn.cirvia.comments.service;

import java.time.Instant;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.comments.dto.AdminCommentDto;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.service.AdminContentQuery;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class AdminCommentService {
    private final CommentRepository comments;
    private final vn.cirvia.posts.service.PostEnforcementSourceService posts;
    private final vn.cirvia.enforcement.service.EnforcementDeletionGuard holds;
    private final AdminAuditService audit;
    public AdminCommentService(CommentRepository comments,vn.cirvia.posts.service.PostEnforcementSourceService posts,vn.cirvia.enforcement.service.EnforcementDeletionGuard holds) {
        this(comments, posts, holds, null);
    }
    @Autowired
    public AdminCommentService(CommentRepository comments,vn.cirvia.posts.service.PostEnforcementSourceService posts,vn.cirvia.enforcement.service.EnforcementDeletionGuard holds, AdminAuditService audit) {
        this.comments = comments;this.posts=posts;this.holds=holds;this.audit=audit;
    }
    @Transactional(readOnly = true)
    public Page<AdminCommentDto> list(String page, String size, String q, String visibility, String postId) {
        var query = AdminContentQuery.of(page, size, q, visibility);
        Long post = postId == null || postId.isBlank() ? null : AdminContentQuery.id(postId);
        return comments.adminPage(query.pattern(), query.visibility(), post, query.page()).map(AdminCommentDto::from);
    }
    @Transactional
    public void delete(String postId, String commentId) {
        delete(postId, commentId, null);
    }
    @Transactional
    public void delete(String postId, String commentId, Long actorId) {
        long post = AdminContentQuery.id(postId);
        long target=AdminContentQuery.id(commentId);
        var context=comments.reactionContext(target).orElseThrow(()->new ResourceNotFoundException("Bình luận không tồn tại."));
        if(context.getPostId()!=post)throw new BadRequestException("Bình luận không thuộc bài viết này.");
        posts.lock(post);
        if(context.getRootId()!=null)comments.adminLock(context.getRootId());
        var comment = comments.adminLock(target)
                .orElseThrow(() -> new ResourceNotFoundException("Bình luận không tồn tại."));
        if (comment.getPost().getId() != post) throw new BadRequestException("Bình luận không thuộc bài viết này.");
        if (comment.getVisibility() == PostVisibility.DELETED) return;
        String previous = comment.getVisibility().name();
        holds.requireLegacyDelete(vn.cirvia.enforcement.policy.EnforcementPolicy.TargetType.COMMENT,comment.getId());
        var now = Instant.now();
        comment.setVisibility(PostVisibility.DELETED);
        comment.setDeletedAt(now);
        for (var reply : comments.findRepliesByParentIdAndVisibility(comment.getId(), PostVisibility.PUBLISHED)) {
            reply.setVisibility(PostVisibility.DELETED);
            reply.setDeletedAt(now);
        }
        if (audit != null && actorId != null) {
            audit.record(new AuditRecordCommand(
                    actorId,
                    "CONTENT_SOFT_DELETE",
                    "COMMENT",
                    comment.getId(),
                    previous,
                    PostVisibility.DELETED.name(),
                    "Xóa mềm bình luận trực tiếp từ quản lý bình luận.",
                    "POST",
                    post,
                    null,
                    now
            ));
        }
    }
}
