package vn.cirvia.moderation;

import vn.cirvia.posts.entity.PostVisibility;
import static vn.cirvia.moderation.ModerationAnalysis.TargetType;

/** Internal, authorized source snapshot. Never sent to logs or directly exposed as an HTTP response. */
public record ModerationContent(TargetType type, long id, long postId, long authorId, String authorName,
                                String text, PostVisibility visibility, Availability availability) {
    public enum Availability { AVAILABLE, DELETED, PARENT_DELETED }
    public boolean available() { return availability == Availability.AVAILABLE; }
    @Override public String toString() { return "ModerationContent[redacted]"; }
}
