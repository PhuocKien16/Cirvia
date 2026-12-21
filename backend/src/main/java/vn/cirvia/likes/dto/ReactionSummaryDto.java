package vn.cirvia.likes.dto;

import java.util.*;
import vn.cirvia.likes.ReactionType;

public record ReactionSummaryDto(long totalCount, Map<ReactionType,Long> counts,
                                 ReactionType myReaction, long likeCount, boolean isLiked) {
    public static ReactionSummaryDto of(Map<ReactionType,Long> values, ReactionType mine) {
        Map<ReactionType,Long> counts=new EnumMap<>(ReactionType.class);
        for(var type:ReactionType.values()) counts.put(type,values.getOrDefault(type,0L));
        return new ReactionSummaryDto(counts.values().stream().mapToLong(Long::longValue).sum(),
                Collections.unmodifiableMap(counts),mine,counts.get(ReactionType.LIKE),mine==ReactionType.LIKE);
    }
    public static final ReactionSummaryDto EMPTY=of(Map.of(),null);
}
