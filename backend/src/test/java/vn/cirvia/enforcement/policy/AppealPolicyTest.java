package vn.cirvia.enforcement.policy;

import static org.junit.jupiter.api.Assertions.*;
import static vn.cirvia.enforcement.policy.EnforcementPolicy.*;
import static vn.cirvia.enforcement.policy.AppealPolicy.*;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;

class AppealPolicyTest {
    private final AppealPolicy policy = new AppealPolicy();
    private final Actor owner = new Actor(4, UserRole.USER, UserStatus.ACTIVE);
    private final Actor admin = new Actor(9, UserRole.ADMIN, UserStatus.ACTIVE);
    private final RecordedDecision decision = new RecordedDecision(70, 4, Action.HIDE, true);
    private final Appeal submitted = new Appeal(80, 70, 4, Status.SUBMITTED, 0);

    private void denied(RejectionCode code, Runnable operation) {
        assertEquals(code, assertThrows(Rejected.class, operation::run).code());
    }

    @Test void onlyOwnerCanSubmitAgainstConcreteActiveHide() {
        var result = policy.submit(owner, decision, "  Xin xem xét lại ngữ cảnh  ", false);
        assertEquals(70, result.decisionId()); assertEquals(owner.id(), result.ownerId());
        assertEquals(Status.SUBMITTED, result.status());
        assertEquals("Xin xem xét lại ngữ cảnh", result.reason());
        denied(RejectionCode.FORBIDDEN, () -> policy.submit(admin, decision, "Lý do", false));
    }

    @Test void suspendedOwnerOrMissingActorCannotSubmit() {
        denied(RejectionCode.FORBIDDEN, () -> policy.submit(new Actor(4, UserRole.USER, UserStatus.SUSPENDED), decision, "Lý do", false));
        denied(RejectionCode.FORBIDDEN, () -> policy.submit(null, decision, "Lý do", false));
    }

    @Test void noAppealOfRestoreOrAlreadyReleasedHide() {
        for (var source : List.of(new RecordedDecision(71, 4, Action.RESTORE, false), new RecordedDecision(70, 4, Action.HIDE, false))) {
            denied(RejectionCode.INVALID_TRANSITION, () -> policy.submit(owner, source, "Lý do", false));
        }
    }

    @Test void secondAppealForSameDecisionIsRejectedRatherThanNotifiedAgain() {
        denied(RejectionCode.DUPLICATE_APPEAL, () -> policy.submit(owner, decision, "Lý do", true));
    }

    @Test void submissionAndReviewReasonsAreRequiredAndBounded() {
        for (var reason : new String[] { null, "", " \t\n", "x".repeat(1001) }) {
            denied(RejectionCode.INVALID_INPUT, () -> policy.submit(owner, decision, reason, false));
            denied(RejectionCode.INVALID_INPUT, () -> policy.review(admin, submitted, new ReviewCommand(Status.ACCEPTED, 0, reason)));
        }
    }

    @ParameterizedTest @EnumSource(value = Status.class, names = {"ACCEPTED", "REJECTED"})
    void activeAdminCanPlanTerminalReviewWithoutEnforcementSideEffect(Status outcome) {
        var result = policy.review(admin, submitted, new ReviewCommand(outcome, 0, "Đã xem xét ngữ cảnh"));
        assertTrue(result.changed()); assertEquals(Status.SUBMITTED, result.before());
        assertEquals(outcome, result.after()); assertEquals(admin.id(), result.reviewerId());
        assertEquals(Status.SUBMITTED, submitted.status());
        assertTrue(decision.activeHide()); // accepting an appeal never releases a hide in this policy
    }

    @Test void ownerAndSuspendedAdminCannotReview() {
        for (var actor : List.of(owner, new Actor(9, UserRole.ADMIN, UserStatus.SUSPENDED))) {
            denied(RejectionCode.FORBIDDEN, () -> policy.review(actor, submitted, new ReviewCommand(Status.REJECTED, 0, "Lý do")));
        }
    }

    @Test void reviewCannotChangeTerminalOutcomeOrReopen() {
        var accepted = new Appeal(80, 70, 4, Status.ACCEPTED, 1);
        denied(RejectionCode.INVALID_TRANSITION, () -> policy.review(admin, accepted, new ReviewCommand(Status.REJECTED, 1, "Lý do")));
        denied(RejectionCode.INVALID_INPUT, () -> policy.review(admin, accepted, new ReviewCommand(Status.SUBMITTED, 1, "Lý do")));
    }

    @Test void repeatedTerminalOutcomeHasNoNewSideEffectPlan() {
        var accepted = new Appeal(80, 70, 4, Status.ACCEPTED, 1);
        assertFalse(policy.review(admin, accepted, new ReviewCommand(Status.ACCEPTED, 1, "Lặp lại")).changed());
    }

    @Test void staleAppealReviewIsRejectedIncludingDuplicateOutcome() {
        var accepted = new Appeal(80, 70, 4, Status.ACCEPTED, 1);
        denied(RejectionCode.STALE_STATE, () -> policy.review(admin, accepted, new ReviewCommand(Status.ACCEPTED, 0, "Lý do")));
    }

    @Test void malformedInputFailsClosed() {
        denied(RejectionCode.INVALID_INPUT, () -> new RecordedDecision(0, 4, Action.HIDE, true));
        denied(RejectionCode.INVALID_INPUT, () -> new Appeal(80, 70, 4, null, 0));
        denied(RejectionCode.INVALID_INPUT, () -> policy.review(admin, submitted, null));
        denied(RejectionCode.INVALID_INPUT, () -> policy.submit(owner, null, "Lý do", false));
    }
}
