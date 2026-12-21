package vn.cirvia.likes.dto;

import java.util.Map;
import vn.cirvia.likes.ReactionType;

/** Counts after account/block filtering, before the selected reaction filter. */
public record VisibleReactionSummaryDto(long totalCount, Map<ReactionType, Long> counts) {
    public static VisibleReactionSummaryDto of(Map<ReactionType, Long> counts) {
        var normalized = ReactionSummaryDto.of(counts, null);
        return new VisibleReactionSummaryDto(normalized.totalCount(), normalized.counts());
    }
}
