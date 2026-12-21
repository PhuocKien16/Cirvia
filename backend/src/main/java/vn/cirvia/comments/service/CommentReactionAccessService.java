package vn.cirvia.comments.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.service.PostReactionAccessService;
import vn.cirvia.posts.entity.PostVisibility;

@Service
public class CommentReactionAccessService {
    private final CommentRepository comments;
    private final PostReactionAccessService posts;
    public CommentReactionAccessService(CommentRepository comments,PostReactionAccessService posts) { this.comments=comments;this.posts=posts; }
    @Transactional(readOnly=true) public boolean canRead(long viewer,long postId,long commentId){return posts.canRead(viewer,postId)&&comments.publicReactionTarget(postId,commentId,viewer).isPresent();}
    @Transactional(readOnly=true) public long notificationOwner(long id){return comments.reactionContext(id).orElseThrow(PostReactionAccessService::unavailable).getAuthorId();}
    @Transactional(readOnly=true)
    public void read(long viewer,long postId,long commentId) {
        posts.read(viewer,postId);
        comments.publicReactionTarget(postId,commentId,viewer).orElseThrow(PostReactionAccessService::unavailable);
    }
    /** Returns a source only after the same post/root/comment locks used by public interactions. */
    @Transactional(propagation=Propagation.MANDATORY)
    public vn.cirvia.comments.entity.Comment reportTarget(long viewer,long commentId) {
        var context=comments.reactionContext(commentId).orElseThrow(PostReactionAccessService::unavailable);
        posts.reportTarget(viewer,context.getPostId());
        if(context.getRootId()!=null){var root=comments.adminLock(context.getRootId()).orElseThrow(PostReactionAccessService::unavailable);if(root.getVisibility()!=PostVisibility.PUBLISHED||root.getDeletedAt()!=null||!root.getPost().getId().equals(context.getPostId())||root.getParentComment()!=null||root.getAuthor().getStatus()!=vn.cirvia.users.entity.UserStatus.ACTIVE)throw PostReactionAccessService.unavailable();}
        var row=comments.adminLock(commentId).orElseThrow(PostReactionAccessService::unavailable);
        if(row.getVisibility()!=PostVisibility.PUBLISHED||row.getDeletedAt()!=null||row.getAuthor().getStatus()!=vn.cirvia.users.entity.UserStatus.ACTIVE)throw PostReactionAccessService.unavailable();
        return row;
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public void lock(long viewer,long postId,long commentId) {
        var context=comments.reactionContext(commentId).orElseThrow(PostReactionAccessService::unavailable);
        if(context.getPostId()!=postId)throw PostReactionAccessService.unavailable();
        List<Long> authors=new ArrayList<>(List.of(context.getAuthorId()));
        if(context.getRootAuthorId()!=null)authors.add(context.getRootAuthorId());
        posts.lock(viewer,postId,authors);
        if(context.getRootId()!=null) {
            var root=comments.adminLock(context.getRootId()).orElseThrow(PostReactionAccessService::unavailable);
            if(root.getPost().getId()!=postId || root.getParentComment()!=null || root.getDeletedAt()!=null || root.getVisibility()!=PostVisibility.PUBLISHED)throw PostReactionAccessService.unavailable();
        }
        var row=comments.adminLock(commentId).orElseThrow(PostReactionAccessService::unavailable);
        if(row.getPost().getId()!=postId || row.getDeletedAt()!=null || row.getVisibility()!=PostVisibility.PUBLISHED)throw PostReactionAccessService.unavailable();
    }
}
