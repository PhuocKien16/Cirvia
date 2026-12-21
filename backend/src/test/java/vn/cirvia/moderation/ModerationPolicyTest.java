package vn.cirvia.moderation;

import java.time.Instant;
import java.util.*;
import org.junit.jupiter.api.Test;
import vn.cirvia.moderation.config.ModerationProperties;
import static org.junit.jupiter.api.Assertions.*;
import static vn.cirvia.moderation.ModerationAnalysis.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

class ModerationPolicyTest {
    @Test void noFlagIsAdvisoryAllowAndScoringIsDisabledByDefault() {
        var decision = new ModerationPolicy(properties(true, TEST_KEY, 1)).evaluate(classification(false, ""));
        assertEquals(RecommendedAction.ALLOW, decision.recommendedAction()); assertEquals(PriorityLevel.LOW, decision.priorityLevel());
        assertNull(decision.riskPriorityScore()); assertTrue(decision.reasonCodes().contains("NO_PROVIDER_FLAG_ADVISORY_ONLY"));
    }
    @Test void anyCategoryFlagRequiresReviewEvenIfTopFlagDisagrees() {
        var decision = new ModerationPolicy(properties(true, TEST_KEY, 1)).evaluate(classification(false, "harassment"));
        assertEquals(RecommendedAction.REVIEW, decision.recommendedAction()); assertEquals(PriorityLevel.MEDIUM, decision.priorityLevel());
        assertTrue(decision.reasonCodes().contains("CATEGORY:harassment"));
    }
    @Test void severeCategoryBypassesLowWeightedPriorityScore() {
        var ranking = new ModerationProperties.Ranking(true, "test-calibration-v1",
                Map.of("harassment/threatening", .001, "harassment", 1.0), 25.0, 80.0);
        var decision = new ModerationPolicy(properties(true, TEST_KEY, 1, ranking)).evaluate(classification(true, "harassment/threatening"));
        assertTrue(decision.riskPriorityScore() < 1); assertEquals(PriorityLevel.HIGH, decision.priorityLevel());
        assertEquals(RecommendedAction.REVIEW, decision.recommendedAction()); assertTrue(decision.reasonCodes().contains("SEVERE_CATEGORY_OVERRIDE"));
    }
    @Test void optionalRankingNeedsExplicitVersionWeightsAndThresholds() {
        assertThrows(IllegalArgumentException.class, () -> new ModerationProperties.Ranking(true, "unconfigured", Map.of(), null, null));
        assertThrows(IllegalArgumentException.class, () -> new ModerationProperties.Ranking(true, "v1", Map.of("hate", 1.5), 30.0, 80.0));
        var policy = new ModerationPolicy(properties(true, TEST_KEY, 1,
                new ModerationProperties.Ranking(true, "test-calibration-v2", Map.of("harassment", 1.0), 25.0, 80.0)));
        var result = policy.evaluate(classification(true, "harassment"));
        assertEquals(93.0, result.riskPriorityScore()); assertEquals(PriorityLevel.HIGH, result.priorityLevel());
        assertTrue(result.ruleVersion().contains("test-calibration-v2"));
    }
    @Test void unavailableAndFailedScansHaveNoAllowActionOrRiskScore() {
        var policy = new ModerationPolicy(properties(true, TEST_KEY, 1));
        for (var result : List.of(ModerationProvider.Result.unavailable("TIMEOUT", 1),
                ModerationProvider.Result.failure(ModerationProvider.Status.FAILED, "INVALID_RESPONSE", 1))) {
            var decision = policy.evaluate(result);
            assertNull(decision.recommendedAction()); assertNull(decision.priorityLevel()); assertNull(decision.riskPriorityScore());
            assertTrue(decision.reasonCodes().get(0).startsWith("NOT_SCANNED:"));
        }
    }
    @Test void nullableCategoryRemainsUnknownAndDoesNotBecomeFalse() {
        var source = classification(false, ""); var flags = new LinkedHashMap<>(source.categoryFlags()); flags.put("illicit", null);
        var result = new ModerationProvider.Result(source.analysisStatus(), false, flags, source.categoryScores(), source.categoryAppliedInputTypes(),
                source.model(), source.providerRequestId(), null, 1);
        var decision = new ModerationPolicy(properties(true, TEST_KEY, 1)).evaluate(result);
        assertEquals(RecommendedAction.REVIEW, decision.recommendedAction()); assertTrue(decision.reasonCodes().contains("CATEGORY_UNAVAILABLE:illicit"));
    }
    @Test void incompleteCompletedProviderDataIsRejected() {
        assertThrows(IllegalArgumentException.class, () -> new ModerationProvider.Result(ModerationProvider.Status.COMPLETED,
                null, Map.of(), Map.of(), Map.of(), null, null, null, 1));
    }
    @Test void unknownWeightCannotSilentlyInventZeroAndKnownMissingSignalStaysUnscored() {
        assertThrows(IllegalArgumentException.class,()->new ModerationProperties.Ranking(true,"test-v1",Map.of("invented-category",1.0),25.0,80.0));
        var policy=new ModerationPolicy(properties(true,TEST_KEY,1,new ModerationProperties.Ranking(true,"test-v1",Map.of("hate",1.0),25.0,80.0)));
        var result=new ModerationProvider.Result(ModerationProvider.Status.COMPLETED,false,Map.of("harassment",false),Map.of("harassment",.01),Map.of("harassment",List.of("text")),"test-model","modr-test",null,1);
        assertNull(policy.evaluate(result).riskPriorityScore());assertTrue(policy.evaluate(result).reasonCodes().contains("RANKING_INPUT_UNAVAILABLE"));
    }
    @Test void reviewOrderingIsStableByPriorityScoreTimeThenId() {
        Instant now = Instant.parse("2026-11-18T00:00:00Z");
        var rows = new ArrayList<>(List.of(new ReviewOrdering.Candidate(4, PriorityLevel.LOW, 99.0, now.minusSeconds(10)),
                new ReviewOrdering.Candidate(3, PriorityLevel.HIGH, 1.0, now),
                new ReviewOrdering.Candidate(2, PriorityLevel.HIGH, 1.0, now),
                new ReviewOrdering.Candidate(1, PriorityLevel.MEDIUM, null, now)));
        rows.sort(ReviewOrdering.ORDER); assertEquals(List.of(2L, 3L, 1L, 4L), rows.stream().map(ReviewOrdering.Candidate::id).toList());
    }
}
