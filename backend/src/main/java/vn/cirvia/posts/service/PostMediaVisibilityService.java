package vn.cirvia.posts.service;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.UserStatus;
@Service public class PostMediaVisibilityService {
    public record Reference(long ownerId,boolean published){}
    private final PostRepository posts;
    public PostMediaVisibilityService(PostRepository posts){this.posts=posts;}
    @Transactional(readOnly=true) public List<Reference> references(String url){return posts.mediaReferences(url).stream().map(r->new Reference(r.getOwnerId(),r.getVisibility()==PostVisibility.PUBLISHED&&r.getDeletedAt()==null&&r.getAuthorStatus()==UserStatus.ACTIVE)).toList();}
}
