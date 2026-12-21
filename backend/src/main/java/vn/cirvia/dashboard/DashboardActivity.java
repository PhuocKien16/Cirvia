package vn.cirvia.dashboard;

import java.time.*;
import java.util.List;

public final class DashboardActivity {
    private DashboardActivity() {}
    public enum Mode { DAY, MONTH, YEAR }
    public record Window(int index, Instant start, Instant end, String label) {}
    public record Period(Mode mode, String timezone, Instant startInclusive, Instant endExclusive,
                         String granularity, List<Window> windows) {}
    public record Bucket(Instant start, String label, long newPosts, long newReports, Long resolvedReports) {}
    public record Response(Mode mode, String timezone, Instant startInclusive, Instant endExclusive,
                           String granularity, boolean resolvedReportsComplete,
                           long unbucketedResolvedReports, List<Bucket> buckets) {}
}
