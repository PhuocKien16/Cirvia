package vn.cirvia.moderation;

import java.time.Instant;
import java.util.Comparator;
import vn.cirvia.moderation.ModerationAnalysis.PriorityLevel;

/** Stable ordering specification for review candidates. This is a comparator, not a heap. */
public final class ReviewOrdering {
    private ReviewOrdering() {}
    public record Candidate(long id, PriorityLevel priority, Double riskPriorityScore, Instant evaluatedAt) {}
    public static final Comparator<Candidate> ORDER = Comparator
            .comparingInt((Candidate row) -> -row.priority().ordinal())
            .thenComparing(Candidate::riskPriorityScore, Comparator.nullsLast(Comparator.reverseOrder()))
            .thenComparing(Candidate::evaluatedAt)
            .thenComparingLong(Candidate::id);
}
