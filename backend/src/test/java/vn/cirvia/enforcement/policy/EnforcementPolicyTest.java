package vn.cirvia.enforcement.policy;

import static org.junit.jupiter.api.Assertions.*;
import static vn.cirvia.enforcement.policy.EnforcementPolicy.*;

import java.util.List;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.MethodSource;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;

class EnforcementPolicyTest {
    private final EnforcementPolicy policy = new EnforcementPolicy();
    private final Actor admin = new Actor(9, UserRole.ADMIN, UserStatus.ACTIVE);
    private static final State PUBLISHED = new State(PostVisibility.PUBLISHED, false);
    private static final State HIDDEN = new State(PostVisibility.HIDDEN, false);
    private static final State DELETED = new State(PostVisibility.DELETED, true);

    private Target target(TargetType type, State state, Long hold) {
        return new Target(type, 20, state, type == TargetType.COMMENT ? PUBLISHED : null, null, 3, hold);
    }
    private void denied(RejectionCode code, Runnable operation) {
        assertEquals(code, assertThrows(Rejected.class, operation::run).code());
    }

    @ParameterizedTest @EnumSource(TargetType.class)
    void activeAdminCanPlanHideWithNormalizedReasonAndServerIdentity(TargetType type) {
        var snapshot = target(type, PUBLISHED, null);
        var plan = policy.transition(admin, snapshot, new Command(Action.HIDE, 3, "  Nội dung cần xem xét  "));
        assertTrue(plan.changed());
        assertEquals(PostVisibility.PUBLISHED, plan.before());
        assertEquals(PostVisibility.HIDDEN, plan.after());
        assertEquals(admin.id(), plan.actorId());
        assertEquals("Nội dung cần xem xét", plan.reason());
        assertEquals(PUBLISHED, snapshot.current()); // the immutable plan has no persistence side effect
    }

    @ParameterizedTest @EnumSource(TargetType.class)
    void restoreResolvesExactlyTheRecordedActiveHide(TargetType type) {
        var plan = policy.transition(admin, target(type, HIDDEN, 70L), new Command(Action.RESTORE, 3, "Đã xác minh"));
        assertTrue(plan.changed());
        assertEquals(PostVisibility.PUBLISHED, plan.after());
        assertEquals(70L, plan.resolvesDecisionId());
    }

    @Test void inactiveAndNonAdminActorsCannotPlanEnforcement() {
        for (var actor : List.of(new Actor(4, UserRole.USER, UserStatus.ACTIVE),
                new Actor(9, UserRole.ADMIN, UserStatus.SUSPENDED))) {
            denied(RejectionCode.FORBIDDEN, () -> policy.transition(actor, target(TargetType.POST, PUBLISHED, null),
                    new Command(Action.HIDE, 3, "Lý do")));
        }
        denied(RejectionCode.FORBIDDEN, () -> policy.transition(null, null, null));
    }

    static Stream<String> invalidReasons() { return Stream.of(null, "", "  \n\t", "\u2003", "x".repeat(1001)); }
    @ParameterizedTest @MethodSource("invalidReasons")
    void hideAndRestoreRequireBoundedNonblankReason(String reason) {
        for (Action action : Action.values()) {
            var state = action == Action.HIDE ? PUBLISHED : HIDDEN;
            denied(RejectionCode.INVALID_INPUT, () -> policy.transition(admin,
                    target(TargetType.POST, state, action == Action.HIDE ? null : 70L), new Command(action, 3, reason)));
        }
    }

    @Test void sameStatePlansDoNotAuthorizeAnotherAuditOrNotification() {
        var hidden = policy.transition(admin, target(TargetType.POST, HIDDEN, 70L), new Command(Action.HIDE, 3, "Lặp lại"));
        var restored = policy.transition(admin, target(TargetType.POST, PUBLISHED, null), new Command(Action.RESTORE, 3, "Lặp lại"));
        assertFalse(hidden.changed()); assertFalse(restored.changed());
        assertNull(hidden.resolvesDecisionId()); assertNull(restored.resolvesDecisionId());
    }

    @Test void staleRevisionIsAConflictEvenWhenRequestedStateAlreadyMatches() {
        denied(RejectionCode.STALE_STATE, () -> policy.transition(admin, target(TargetType.POST, HIDDEN, 70L),
                new Command(Action.HIDE, 2, "Lý do")));
    }

    @Test void deletedVisibilityOrTimestampCannotBeHiddenOrResurrected() {
        for (var state : List.of(DELETED, new State(PostVisibility.PUBLISHED, true), new State(PostVisibility.HIDDEN, true))) {
            for (Action action : Action.values()) denied(RejectionCode.TARGET_UNAVAILABLE,
                    () -> policy.transition(admin, target(TargetType.POST, state, null), new Command(action, 3, "Lý do")));
        }
    }

    @Test void unavailableParentPostBlocksCommentRestoreEvenForPublishedChild() {
        for (var parent : List.of(HIDDEN, DELETED, new State(PostVisibility.PUBLISHED, true))) {
            for (var child : List.of(HIDDEN, PUBLISHED)) {
                var comment = new Target(TargetType.COMMENT, 20, child, parent, null, 3, child == HIDDEN ? 70L : null);
                denied(RejectionCode.PARENT_UNAVAILABLE, () -> policy.transition(admin, comment, new Command(Action.RESTORE, 3, "Lý do")));
                assertFalse(policy.publiclyVisible(comment));
            }
        }
    }

    @Test void hiddenOrDeletedRootCommentSuppressesReplyAndBlocksRestore() {
        for (var parent : List.of(HIDDEN, DELETED)) {
            var reply = new Target(TargetType.COMMENT, 21, PUBLISHED, PUBLISHED, parent, 3, null);
            assertFalse(policy.publiclyVisible(reply));
            denied(RejectionCode.PARENT_UNAVAILABLE, () -> policy.transition(admin, reply, new Command(Action.RESTORE, 3, "Lý do")));
        }
    }

    @Test void commentCanReceiveItsOwnHoldWhileParentPostIsHidden() {
        var comment = new Target(TargetType.COMMENT, 20, PUBLISHED, HIDDEN, null, 3, null);
        assertTrue(policy.transition(admin, comment, new Command(Action.HIDE, 3, "Giữ ẩn riêng")).changed());
        assertFalse(policy.publiclyVisible(comment));
    }

    @Test void legacyHideCannotBeSilentlyRestoredWithoutAuditReference() {
        denied(RejectionCode.UNTRACKED_HIDE, () -> policy.transition(admin, target(TargetType.POST, HIDDEN, null),
                new Command(Action.RESTORE, 3, "Lý do")));
    }

    @Test void publishedRowWithActiveHoldFailsClosed() {
        var inconsistent = target(TargetType.POST, PUBLISHED, 70L);
        assertFalse(policy.publiclyVisible(inconsistent));
        denied(RejectionCode.INCONSISTENT_HOLD, () -> policy.transition(admin, inconsistent, new Command(Action.RESTORE, 3, "Lý do")));
    }

    @Test void publicReadRequiresPublishedTargetAndAllPublishedAncestors() {
        assertTrue(policy.publiclyVisible(target(TargetType.POST, PUBLISHED, null)));
        assertTrue(policy.publiclyVisible(new Target(TargetType.COMMENT, 21, PUBLISHED, PUBLISHED, PUBLISHED, 3, null)));
        assertFalse(policy.publiclyVisible(target(TargetType.POST, HIDDEN, 70L)));
        assertFalse(policy.publiclyVisible(target(TargetType.POST, DELETED, null)));
        assertFalse(policy.publiclyVisible(null));
    }

    @Test void malformedSnapshotsAndCommandsFailWithSafeCodes() {
        denied(RejectionCode.INVALID_INPUT, () -> new Target(TargetType.COMMENT, 20, PUBLISHED, null, null, 0, null));
        denied(RejectionCode.INVALID_INPUT, () -> new Target(TargetType.POST, 20, PUBLISHED, PUBLISHED, null, 0, null));
        denied(RejectionCode.INVALID_INPUT, () -> policy.transition(admin, target(TargetType.POST, PUBLISHED, null), null));
        var error = assertThrows(Rejected.class, () -> policy.transition(admin, target(TargetType.POST, PUBLISHED, null),
                new Command(Action.HIDE, 3, "sensitive-fixture".repeat(100))));
        assertEquals("INVALID_INPUT", error.getMessage());
    }
}
