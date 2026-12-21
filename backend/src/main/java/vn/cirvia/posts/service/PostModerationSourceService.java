package vn.cirvia.posts.service;

import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.moderation.ModerationContent;
import vn.cirvia.moderation.ModerationContent.Availability;
import vn.cirvia.moderation.ModerationAnalysis.TargetType;

@Service
public class PostModerationSourceService {
    private final PostRepository posts;
    public PostModerationSourceService(PostRepository posts) { this.posts = posts; }
    @Transactional(readOnly = true)
    public Optional<ModerationContent> snapshot(long id) {
        return posts.adminDetail(id).map(post -> {
            boolean available = post.getVisibility() != PostVisibility.DELETED && post.getDeletedAt() == null;
            return new ModerationContent(TargetType.POST, id, id, post.getAuthor().getId(), post.getAuthor().getDisplayName(),
                    available ? post.getText() : null, post.getVisibility(), available ? Availability.AVAILABLE : Availability.DELETED);
        });
    }
}
