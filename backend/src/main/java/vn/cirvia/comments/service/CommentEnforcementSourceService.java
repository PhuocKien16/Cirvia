package vn.cirvia.comments.service;

import java.time.Instant;
import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.enforcement.EnforcementModels.Source;
import vn.cirvia.enforcement.policy.EnforcementPolicy.*;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.service.PostEnforcementSourceService;

@Service
public class CommentEnforcementSourceService {
    private final CommentRepository comments;private final PostEnforcementSourceService posts;
    public CommentEnforcementSourceService(CommentRepository comments,PostEnforcementSourceService posts){this.comments=comments;this.posts=posts;}
    @Transactional(readOnly=true) public Optional<Source> read(long id){return comments.findById(id).map(this::snapshot);}
    @Transactional(propagation=Propagation.MANDATORY) public Source lock(long id){
        var context=comments.reactionContext(id).orElseThrow(PostEnforcementSourceService::missing);posts.lock(context.getPostId());
        if(context.getRootId()!=null)comments.adminLock(context.getRootId()).orElseThrow(PostEnforcementSourceService::missing);
        return snapshot(comments.adminLock(id).orElseThrow(PostEnforcementSourceService::missing));
    }
    @Transactional(propagation=Propagation.MANDATORY) public void visibility(long id,PostVisibility visibility,Instant now){var row=comments.adminLock(id).orElseThrow(PostEnforcementSourceService::missing);row.setVisibility(visibility);if(visibility==PostVisibility.DELETED)row.setDeletedAt(now);comments.flush();}
    private Source snapshot(Comment row){var post=row.getPost();var root=row.getParentComment();return new Source(TargetType.COMMENT,row.getId(),post.getId(),row.getAuthor().getId(),row.getText(),new State(row.getVisibility(),row.getDeletedAt()!=null),new State(post.getVisibility(),post.getDeletedAt()!=null),root==null?null:new State(root.getVisibility(),root.getDeletedAt()!=null),List.of());}
}
