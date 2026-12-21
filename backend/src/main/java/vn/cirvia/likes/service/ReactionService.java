package vn.cirvia.likes.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.likes.ReactionType;
import vn.cirvia.likes.dto.ReactionSummaryDto;
import vn.cirvia.likes.dto.ReactorPageDto;
import vn.cirvia.likes.dto.VisibleReactionSummaryDto;
import vn.cirvia.likes.repository.ReactionRepository;
import vn.cirvia.posts.service.PostReactionAccessService;
import vn.cirvia.comments.service.CommentReactionAccessService;
import vn.cirvia.users.service.UserLockService;
import vn.cirvia.common.exception.BadRequestException;

@Service
public class ReactionService {
    private final ReactionRepository repository;
    private final PostReactionAccessService posts;
    private final CommentReactionAccessService comments;
    private final UserLockService users;
    private final org.springframework.context.ApplicationEventPublisher events;
    public ReactionService(ReactionRepository repository,PostReactionAccessService posts,CommentReactionAccessService comments,UserLockService users,org.springframework.context.ApplicationEventPublisher events) {
        this.repository=repository;this.posts=posts;this.comments=comments;this.users=users;
        this.events=events;
    }
    private void notifyReaction(long viewer,long post,Long comment){long target=comment==null?post:comment,owner=comment==null?posts.notificationOwner(post):comments.notificationOwner(comment);events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.Activity(comment==null?"POST_REACTION":"COMMENT_REACTION",target,viewer,owner,post,comment,java.time.Instant.now()));}
    @Transactional(readOnly=true)
    public ReactionSummaryDto summary(long viewer,long postId,Long commentId) {
        if(commentId==null)posts.read(viewer,postId);else comments.read(viewer,postId,commentId);
        long target=commentId==null?postId:commentId;
        return repository.summaries(commentId!=null,List.of(target),viewer).get(target);
    }

    @Transactional(readOnly=true, isolation=Isolation.REPEATABLE_READ)
    public ReactorPageDto reactors(long viewer, long postId, Long commentId,
                                   ReactionType type, int page, int size) {
        if (page < 0 || size < 1 || size > 50) {
            throw new BadRequestException("Phân trang cảm xúc không hợp lệ.");
        }
        if (commentId == null) posts.read(viewer, postId); else comments.read(viewer, postId, commentId);
        long target = commentId == null ? postId : commentId;
        var summary = VisibleReactionSummaryDto.of(repository.visibleCounts(commentId != null, viewer, target));
        long total = type == null ? summary.totalCount() : summary.counts().get(type);
        long offset = (long) page * size;
        var items = offset >= total ? List.<vn.cirvia.likes.dto.ReactorDto>of()
                : repository.reactors(commentId != null, viewer, target, type, offset, size);
        long pages = total / size + (total % size == 0 ? 0 : 1);
        return new ReactorPageDto(items, total, pages, page, summary);
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public ReactionSummaryDto set(long viewer,long postId,Long commentId,ReactionType type) {
        authorizeWrite(viewer,postId,commentId);
        long target=commentId==null?postId:commentId;
        boolean changed=type!=null&&repository.mine(commentId!=null,viewer,target)!=type;
        if(type==null)repository.remove(commentId!=null,viewer,target,false);else repository.set(commentId!=null,viewer,target,type);
        if(changed)notifyReaction(viewer,postId,commentId);
        return repository.summaries(commentId!=null,List.of(target),viewer).get(target);
    }
    private void authorizeWrite(long viewer,long postId,Long commentId) {
        if(commentId==null)posts.lock(viewer,postId,List.of());else comments.lock(viewer,postId,commentId);
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public long setLegacyLike(long viewer,long postId) {
        posts.lock(viewer,postId,List.of(),true);
        boolean changed=repository.mine(false,viewer,postId)!=ReactionType.LIKE;
        repository.set(false,viewer,postId,ReactionType.LIKE);
        if(changed)notifyReaction(viewer,postId,null);
        return repository.summaries(false,List.of(postId),viewer).get(postId).likeCount();
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public long removeLegacyLike(long viewer,long postId) {
        // Cleanup remains idempotent for unavailable targets; only the caller's LIKE can be removed.
        users.lockActiveUsers(List.of(viewer));
        repository.remove(false,viewer,postId,true);
        if(!posts.canRead(viewer,postId))return 0;
        return repository.summaries(false,List.of(postId),viewer).get(postId).likeCount();
    }
}
