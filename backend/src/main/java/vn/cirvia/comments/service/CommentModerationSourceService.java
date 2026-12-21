package vn.cirvia.comments.service;

import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.moderation.ModerationContent;
import vn.cirvia.moderation.ModerationContent.Availability;
import vn.cirvia.moderation.ModerationAnalysis.TargetType;

@Service
public class CommentModerationSourceService {
    private final CommentRepository comments;
    public CommentModerationSourceService(CommentRepository comments) { this.comments = comments; }
    @Transactional(readOnly = true)
    public Optional<ModerationContent> snapshot(long id) {
        return comments.findById(id).map(comment -> {
            var availability = comment.getVisibility() == PostVisibility.DELETED || comment.getDeletedAt() != null ? Availability.DELETED
                    : comment.getPost().getVisibility() == PostVisibility.DELETED || comment.getPost().getDeletedAt() != null ? Availability.PARENT_DELETED
                    : Availability.AVAILABLE;
            return new ModerationContent(TargetType.COMMENT, id, comment.getPost().getId(), comment.getAuthor().getId(),
                    comment.getAuthor().getDisplayName(), availability == Availability.AVAILABLE ? comment.getText() : null, comment.getVisibility(), availability);
        });
    }
}
