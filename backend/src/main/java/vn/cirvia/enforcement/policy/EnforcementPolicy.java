package vn.cirvia.enforcement.policy;

import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;

/** Pure transition plans only. No Spring bean, persistence, HTTP permission grant or side effect. */
public final class EnforcementPolicy {
    public enum Action { HIDE, RESTORE }
    public enum TargetType { POST, COMMENT }
    public enum RejectionCode {
        INVALID_INPUT, FORBIDDEN, STALE_STATE, TARGET_UNAVAILABLE,
        PARENT_UNAVAILABLE, UNTRACKED_HIDE, INCONSISTENT_HOLD, DUPLICATE_APPEAL, INVALID_TRANSITION
    }

    public static final class Rejected extends RuntimeException {
        private final RejectionCode code;
        public Rejected(RejectionCode code) { super(code.name()); this.code = code; }
        public RejectionCode code() { return code; }
    }

    /** Integration must load these values from authenticated server state, never a request's adminId/role. */
    public record Actor(long id, UserRole role, UserStatus status) {
        public Actor {
            require(id > 0 && role != null && status != null, RejectionCode.INVALID_INPUT);
        }
    }

    public record State(PostVisibility visibility, boolean deleted) {
        public State { require(visibility != null, RejectionCode.INVALID_INPUT); }
        public boolean published() { return visibility == PostVisibility.PUBLISHED && !deleted; }
    }

    /** revision/activeHideDecisionId describe the proposed durable case, not fields already present on Post. */
    public record Target(TargetType type, long id, State current, State parentPost, State parentComment,
                         long revision, Long activeHideDecisionId) {
        public Target {
            require(type != null && id > 0 && current != null && revision >= 0, RejectionCode.INVALID_INPUT);
            require(activeHideDecisionId == null || activeHideDecisionId > 0, RejectionCode.INVALID_INPUT);
            require(type == TargetType.POST ? parentPost == null && parentComment == null : parentPost != null,
                    RejectionCode.INVALID_INPUT);
        }
    }

    public record Command(Action action, long expectedRevision, String reason) {}
    public record Plan(Action action, PostVisibility before, PostVisibility after, long actorId,
                       String reason, boolean changed, Long resolvesDecisionId) {}

    public Plan transition(Actor actor, Target target, Command command) {
        requireAdmin(actor);
        require(target != null && command != null && command.action() != null && command.expectedRevision() >= 0,
                RejectionCode.INVALID_INPUT);
        String reason = reason(command.reason());
        require(command.expectedRevision() == target.revision(), RejectionCode.STALE_STATE);
        var before = target.current().visibility();
        require(!target.current().deleted() && before != PostVisibility.DELETED, RejectionCode.TARGET_UNAVAILABLE);
        require(before != PostVisibility.PUBLISHED || target.activeHideDecisionId() == null,
                RejectionCode.INCONSISTENT_HOLD);

        if (command.action() == Action.HIDE) {
            return new Plan(Action.HIDE, before, PostVisibility.HIDDEN, actor.id(), reason,
                    before != PostVisibility.HIDDEN, null);
        }

        require(parentsPublished(target), RejectionCode.PARENT_UNAVAILABLE);
        if (before == PostVisibility.PUBLISHED) {
            return new Plan(Action.RESTORE, before, before, actor.id(), reason, false, null);
        }
        // A legacy HIDDEN row has no attributable decision/hold; do not silently release it.
        require(target.activeHideDecisionId() != null, RejectionCode.UNTRACKED_HIDE);
        return new Plan(Action.RESTORE, before, PostVisibility.PUBLISHED, actor.id(), reason, true,
                target.activeHideDecisionId());
    }

    /** A query must apply equivalent predicates before count/page/projection, not filter a returned page. */
    public boolean publiclyVisible(Target target) {
        return target != null && target.current().published() && target.activeHideDecisionId() == null
                && parentsPublished(target);
    }

    private boolean parentsPublished(Target target) {
        return target.type() == TargetType.POST || (target.parentPost().published()
                && (target.parentComment() == null || target.parentComment().published()));
    }

    static void requireActive(Actor actor) {
        require(actor != null && actor.status() == UserStatus.ACTIVE, RejectionCode.FORBIDDEN);
    }
    static void requireAdmin(Actor actor) {
        requireActive(actor);
        require(actor.role() == UserRole.ADMIN, RejectionCode.FORBIDDEN);
    }
    static String reason(String value) {
        require(value != null, RejectionCode.INVALID_INPUT);
        String normalized = value.strip();
        require(!normalized.isBlank() && normalized.length() <= 1000, RejectionCode.INVALID_INPUT);
        return normalized;
    }
    static void require(boolean allowed, RejectionCode code) {
        if (!allowed) throw new Rejected(code);
    }
}
