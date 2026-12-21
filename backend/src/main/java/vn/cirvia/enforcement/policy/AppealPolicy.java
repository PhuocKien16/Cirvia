package vn.cirvia.enforcement.policy;

import static vn.cirvia.enforcement.policy.EnforcementPolicy.*;

/** Candidate appeal rules, isolated until schema/API approval. Accepting does not restore content. */
public final class AppealPolicy {
    public enum Status { SUBMITTED, ACCEPTED, REJECTED }
    public record RecordedDecision(long id, long ownerId, Action action, boolean activeHide) {
        public RecordedDecision {
            require(id > 0 && ownerId > 0 && action != null, RejectionCode.INVALID_INPUT);
        }
    }
    public record Appeal(long id, long decisionId, long ownerId, Status status, long revision) {
        public Appeal {
            require(id > 0 && decisionId > 0 && ownerId > 0 && status != null && revision >= 0,
                    RejectionCode.INVALID_INPUT);
        }
    }
    public record Submission(long decisionId, long ownerId, String reason, Status status) {}
    public record ReviewCommand(Status outcome, long expectedRevision, String reason) {}
    public record ReviewPlan(Status before, Status after, long reviewerId, String reason, boolean changed) {}

    public Submission submit(Actor actor, RecordedDecision decision, String appealReason, boolean alreadyExists) {
        requireActive(actor);
        require(decision != null, RejectionCode.INVALID_INPUT);
        require(actor.id() == decision.ownerId(), RejectionCode.FORBIDDEN);
        String reason = reason(appealReason);
        require(decision.action() == Action.HIDE && decision.activeHide(), RejectionCode.INVALID_TRANSITION);
        // Minimal proposal: one appeal total per hide decision, including after a terminal outcome.
        require(!alreadyExists, RejectionCode.DUPLICATE_APPEAL);
        return new Submission(decision.id(), actor.id(), reason, Status.SUBMITTED);
    }

    public ReviewPlan review(Actor actor, Appeal appeal, ReviewCommand command) {
        requireAdmin(actor);
        require(appeal != null && command != null && command.expectedRevision() >= 0
                && (command.outcome() == Status.ACCEPTED || command.outcome() == Status.REJECTED),
                RejectionCode.INVALID_INPUT);
        String reason = reason(command.reason());
        require(appeal.revision() == command.expectedRevision(), RejectionCode.STALE_STATE);
        if (appeal.status() == command.outcome()) {
            return new ReviewPlan(appeal.status(), appeal.status(), actor.id(), reason, false);
        }
        require(appeal.status() == Status.SUBMITTED, RejectionCode.INVALID_TRANSITION);
        return new ReviewPlan(appeal.status(), command.outcome(), actor.id(), reason, true);
    }
}
