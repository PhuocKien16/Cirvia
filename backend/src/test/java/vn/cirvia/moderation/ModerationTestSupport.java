package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import java.time.Duration;
import java.util.Map;
import java.util.TreeSet;
import java.util.LinkedHashMap;
import java.util.List;
import vn.cirvia.moderation.config.ModerationProperties;

final class ModerationTestSupport {
    static final String TEST_KEY = "test-only-not-an-openai-credential";
    static final ObjectMapper JSON = new ObjectMapper();
    static ModerationProperties properties(boolean enabled, String key, int attempts) {
        return properties(enabled, key, attempts, new ModerationProperties.Ranking(false, "unconfigured", Map.of(), null, null));
    }
    static ModerationProperties properties(boolean enabled, String key, int attempts, ModerationProperties.Ranking ranking) {
        return new ModerationProperties(enabled, key, "omni-moderation-latest", Duration.ofMillis(100), Duration.ofMillis(150),
                Duration.ZERO, attempts, 1, 2, 3, Duration.ofHours(1), Duration.ofSeconds(30), "test-flags-v1", ranking);
    }
    /** Synthetic provider responses for tests only; these are not measured Vietnamese model performance. */
    static ObjectNode response(boolean flagged, String category) {
        var root = JSON.createObjectNode(); root.put("id", "modr-test-fixture"); root.put("model", "omni-moderation-test-snapshot");
        var result = root.putArray("results").addObject(); result.put("flagged", flagged);
        var flags = result.putObject("categories"); var scores = result.putObject("category_scores");
        var types = result.putObject("category_applied_input_types");
        for (String key : new TreeSet<>(OpenAiModerationProvider.CATEGORIES)) {
            flags.put(key, key.equals(category)); scores.put(key, key.equals(category) ? .93 : .001);
            types.putArray(key).add("text");
        }
        return root;
    }
    static ModerationProvider.Result classification(boolean flagged, String category) {
        var flags = new LinkedHashMap<String, Boolean>(); var scores = new LinkedHashMap<String, Double>();
        var types = new LinkedHashMap<String, List<String>>();
        for (String key : OpenAiModerationProvider.CATEGORIES) {
            flags.put(key, key.equals(category)); scores.put(key, key.equals(category) ? .93 : .001); types.put(key, List.of("text"));
        }
        return new ModerationProvider.Result(ModerationProvider.Status.COMPLETED, flagged, flags, scores, types,
                "omni-moderation-test", "modr-test-fixture", null, 1);
    }
}
