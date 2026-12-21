package vn.cirvia.moderation;

import java.util.ArrayList;
import java.util.Set;
import org.springframework.stereotype.Component;
import vn.cirvia.moderation.config.ModerationProperties;
import static vn.cirvia.moderation.ModerationAnalysis.*;

@Component
public class ModerationPolicy {
    private static final Set<String> SEVERE = Set.of("sexual/minors", "hate/threatening", "harassment/threatening",
            "self-harm/intent", "self-harm/instructions", "violence/graphic", "illicit/violent");
    private final ModerationProperties properties;
    public ModerationPolicy(ModerationProperties properties) { this.properties = properties; }
    public String identity() {
        return properties.ruleVersion() + (properties.ranking().enabled() ? ":" + properties.ranking().version() : ":no-score");
    }
    public Decision evaluate(ModerationProvider.Result result) {
        if (result.analysisStatus() != ModerationProvider.Status.COMPLETED) {
            return new Decision(null, null, null, identity(), java.util.List.of("NOT_SCANNED:" + result.errorCode()));
        }
        var reasons = new ArrayList<String>();
        if (Boolean.TRUE.equals(result.providerFlagged())) reasons.add("PROVIDER_FLAGGED");
        result.categoryFlags().entrySet().stream().sorted(java.util.Map.Entry.comparingByKey()).forEach(entry -> {
            String key=entry.getKey();Boolean value=entry.getValue();
            if (Boolean.TRUE.equals(value)) reasons.add("CATEGORY:" + key);
            else if (value == null) reasons.add("CATEGORY_UNAVAILABLE:" + key);
        });
        boolean severe = SEVERE.stream().anyMatch(key -> Boolean.TRUE.equals(result.categoryFlags().get(key)));
        boolean review = !reasons.isEmpty();
        Double score = null;
        var ranking = properties.ranking();
        if (ranking.enabled() && result.categoryScores().keySet().containsAll(ranking.weights().keySet())) {
            score = ranking.weights().entrySet().stream()
                    .mapToDouble(entry -> entry.getValue() * result.categoryScores().get(entry.getKey()) * 100)
                    .max().orElse(0);
        }
        if(ranking.enabled()&&score==null)reasons.add("RANKING_INPUT_UNAVAILABLE");
        PriorityLevel priority = severe ? PriorityLevel.HIGH : review ? PriorityLevel.MEDIUM : PriorityLevel.LOW;
        if (review && score != null && !severe) priority = score >= ranking.highThreshold() ? PriorityLevel.HIGH
                : score >= ranking.mediumThreshold() ? PriorityLevel.MEDIUM : PriorityLevel.LOW;
        if (severe) reasons.add("SEVERE_CATEGORY_OVERRIDE");
        if (reasons.isEmpty()) reasons.add("NO_PROVIDER_FLAG_ADVISORY_ONLY");
        // WARNING is reserved: no approved mild-warning policy or enforcement exists in T25A.
        return new Decision(review ? RecommendedAction.REVIEW : RecommendedAction.ALLOW, priority, score, identity(), reasons);
    }
}
