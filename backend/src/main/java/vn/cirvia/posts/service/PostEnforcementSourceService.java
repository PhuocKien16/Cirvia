package vn.cirvia.posts.service;

import java.time.Instant;
import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.enforcement.EnforcementModels.Source;
import vn.cirvia.enforcement.policy.EnforcementPolicy.*;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;

@Service
public class PostEnforcementSourceService {
    private final PostRepository posts;private final PostMediaService media;
    public PostEnforcementSourceService(PostRepository posts,PostMediaService media){this.posts=posts;this.media=media;}
    @Transactional(readOnly=true) public Optional<Source> read(long id){return posts.adminDetail(id).map(this::snapshot);}
    @Transactional(propagation=Propagation.MANDATORY) public Source lock(long id){return snapshot(posts.lockForBookmark(id).orElseThrow(PostEnforcementSourceService::missing));}
    @Transactional(propagation=Propagation.MANDATORY) public void visibility(long id,PostVisibility visibility,Instant now){var row=posts.lockForBookmark(id).orElseThrow(PostEnforcementSourceService::missing);row.setVisibility(visibility);if(visibility==PostVisibility.DELETED)row.setDeletedAt(now);posts.flush();}
    private Source snapshot(Post row){return new Source(TargetType.POST,row.getId(),row.getId(),row.getAuthor().getId(),row.getText(),new State(row.getVisibility(),row.getDeletedAt()!=null),null,null,media.currentUrls(row));}
    public static ResourceNotFoundException missing(){return new ResourceNotFoundException("Không tìm thấy nội dung xử lý.");}
}
