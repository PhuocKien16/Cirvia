package vn.cirvia.moderation;

import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

public interface ModerationProvider {
    Result analyze(String text);

    enum Status { COMPLETED, FAILED, UNAVAILABLE }
    record Result(Status analysisStatus, Boolean providerFlagged, Map<String, Boolean> categoryFlags,
                  Map<String, Double> categoryScores, Map<String, List<String>> categoryAppliedInputTypes,
                  String model, String providerRequestId, String errorCode, int attempts) {
        public Result {
            Objects.requireNonNull(analysisStatus, "analysisStatus");
            if (analysisStatus == Status.COMPLETED && (providerFlagged == null || categoryFlags.isEmpty()
                    || !categoryFlags.keySet().equals(categoryScores.keySet())
                    || !categoryFlags.keySet().equals(categoryAppliedInputTypes.keySet())
                    || model == null || model.isBlank() || providerRequestId == null || providerRequestId.isBlank())) {
                throw new IllegalArgumentException("Incomplete provider classification");
            }
            // LinkedHashMap preserves nullable illicit flags; Map.copyOf would reject those documented nulls.
            categoryFlags = Collections.unmodifiableMap(new LinkedHashMap<>(categoryFlags));
            categoryScores = Collections.unmodifiableMap(new LinkedHashMap<>(categoryScores));
            var inputTypes = new LinkedHashMap<String, List<String>>();
            categoryAppliedInputTypes.forEach((key, value) -> inputTypes.put(key, List.copyOf(value)));
            categoryAppliedInputTypes = Collections.unmodifiableMap(inputTypes);
        }
        public static Result unavailable(String code, int attempts) { return failure(Status.UNAVAILABLE, code, attempts); }
        public static Result failure(Status status, String code, int attempts) {
            return new Result(status, null, Map.of(), Map.of(), Map.of(), null, null, code, attempts);
        }
    }
}
