package vn.cirvia.moderation;

import java.time.Instant;
import java.util.List;

public record ModerationAnalysis(long observationId, TargetType targetType, long targetId,
                                 String contentFingerprint, ModerationProvider.Result provider,
                                 Decision decision, Instant evaluatedAt, StorageStatus storageStatus) {
    public enum TargetType { POST, COMMENT }
    public enum StorageStatus { IN_MEMORY_ONLY }
    public enum RecommendedAction { ALLOW, WARNING, REVIEW }
    public enum PriorityLevel { LOW, MEDIUM, HIGH }
    public record Decision(RecommendedAction recommendedAction, PriorityLevel priorityLevel,
                           Double riskPriorityScore, String ruleVersion, List<String> reasonCodes) {
        public Decision { reasonCodes = List.copyOf(reasonCodes); }
    }
}
