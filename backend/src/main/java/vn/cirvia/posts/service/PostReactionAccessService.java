package vn.cirvia.posts.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.service.UserLockService;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.common.exception.*;

/** Public authorization boundary without depending on PostService/LikeService. */
@Service
public class PostReactionAccessService {
    private final PostRepository posts;
    private final UserLockService users;
    private final BlockPolicyService blocks;
    public PostReactionAccessService(PostRepository posts,UserLockService users,BlockPolicyService blocks) {
        this.posts=posts;this.users=users;this.blocks=blocks;
    }
    public static ResourceNotFoundException unavailable() { return new ResourceNotFoundException("Nội dung không còn khả dụng."); }
    @Transactional(readOnly=true) public long notificationOwner(long postId){return posts.bookmarkAuthor(postId).orElseThrow(PostReactionAccessService::unavailable);}
    @Transactional(readOnly=true)
    public void read(long viewer,long postId) {
        if(!canRead(viewer,postId))throw unavailable();
    }
    @Transactional(readOnly=true)
    public boolean canRead(long viewer,long postId) {
        return viewer>0 && postId>0 && !posts.accessibleSharedPosts(viewer,List.of(postId)).isEmpty();
    }
    /** Reuses the public-source authorization/locking boundary for report creation. */
    @Transactional(propagation=Propagation.MANDATORY)
    public Post reportTarget(long viewer,long postId) {
        // Reporting harassment remains available across a block; source visibility still applies.
        long author=posts.bookmarkAuthor(postId).orElseThrow(PostReactionAccessService::unavailable);
        users.lockActiveUsers(new TreeSet<>(List.of(viewer,author)));
        var row=posts.lockForBookmark(postId).orElseThrow(PostReactionAccessService::unavailable);
        if(row.getVisibility()!=PostVisibility.PUBLISHED||row.getDeletedAt()!=null||row.getAuthor().getStatus()!=UserStatus.ACTIVE)throw unavailable();
        return row;
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public void lock(long viewer,long postId,Collection<Long> extraAuthors) {
        lock(viewer,postId,extraAuthors,false);
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public void lock(long viewer,long postId,Collection<Long> extraAuthors,boolean legacy) {
        if(viewer<1 || postId<1)throw unavailable();
        long author=posts.bookmarkAuthor(postId).orElseThrow(PostReactionAccessService::unavailable);
        Set<Long> people=new TreeSet<>(extraAuthors);people.add(viewer);people.add(author);
        users.lockActiveUsers(people);
        try { for(long person:people)blocks.requireInteraction(viewer,person); }
        catch(ForbiddenException denied) { if(legacy)throw denied;throw unavailable(); }
        var post=posts.lockForBookmark(postId).orElseThrow(PostReactionAccessService::unavailable);
        if(post.getVisibility()!=PostVisibility.PUBLISHED || post.getDeletedAt()!=null || post.getAuthor().getStatus()!=UserStatus.ACTIVE)throw unavailable();
    }
}
