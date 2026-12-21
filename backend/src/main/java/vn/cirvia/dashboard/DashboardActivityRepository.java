package vn.cirvia.dashboard;

import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import vn.cirvia.dashboard.DashboardActivity.Period;

@Repository
public class DashboardActivityRepository {
    public enum Metric { POSTS, REPORTS, RESOLVED }
    private static final DateTimeFormatter UTC = DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm:ss.SSSSSS").withZone(ZoneOffset.UTC);
    private final JdbcTemplate jdbc;
    public DashboardActivityRepository(JdbcTemplate jdbc) { this.jdbc=jdbc; }

    public Map<Integer,Long> aggregate(Period period, Metric metric) {
        // Values are bound, identifiers selected only from the internal enum. Three bounded set-based queries,
        // never one request/query per bucket. Explicit UTC calendar boundaries also work without MySQL TZ tables.
        String table=metric==Metric.POSTS?"posts":"reports";
        String time=metric==Metric.RESOLVED?"reviewed_at":"created_at";
        String terminal=metric==Metric.RESOLVED?" AND r.state IN ('RESOLVED','DISMISSED')":"";
        var transition=DashboardActivityService.ZONE.getRules().nextTransition(period.startInclusive().minusNanos(1));
        if(transition==null || !transition.getInstant().isBefore(period.endExclusive())) {
            String part=switch(period.granularity()){case "HOUR"->"HOUR";case "DAY"->"DAY";default->"MONTH";};
            int shift=period.granularity().equals("HOUR")?0:1;
            String sql="SELECT EXTRACT("+part+" FROM TIMESTAMPADD(SECOND, ?, r."+time+"))-"+shift+" AS bucket_no, COUNT(*) AS total FROM "+table+
                " r WHERE r."+time+">=CAST(? AS DATETIME(6)) AND r."+time+"<CAST(? AS DATETIME(6))"+terminal+" GROUP BY bucket_no ORDER BY bucket_no";
            return jdbc.query(sql,rs->{Map<Integer,Long> values=new HashMap<>();while(rs.next())values.put(rs.getInt(1),rs.getLong(2));return values;},
                period.startInclusive().atZone(DashboardActivityService.ZONE).getOffset().getTotalSeconds(),UTC.format(period.startInclusive()),UTC.format(period.endExclusive()));
        }
        // Historical/future TZ rule changes: use exact independently computed boundaries, never assume fixed 24h days.
        List<Object> args=new ArrayList<>();
        var rows=new ArrayList<String>();
        for (var window:period.windows()) {
            rows.add("SELECT "+window.index()+" AS bucket_no, CAST(? AS DATETIME(6)) AS bucket_start, CAST(? AS DATETIME(6)) AS bucket_end");
            args.add(UTC.format(window.start()));args.add(UTC.format(window.end()));
        }
        String sql="SELECT b.bucket_no, COUNT(r.id) AS total FROM ("+String.join(" UNION ALL ",rows)+") b LEFT JOIN "+table+
            " r ON r."+time+">=b.bucket_start AND r."+time+"<b.bucket_end"+terminal+" GROUP BY b.bucket_no ORDER BY b.bucket_no";
        return jdbc.query(sql, rs -> {Map<Integer,Long> values=new HashMap<>();while(rs.next())values.put(rs.getInt(1),rs.getLong(2));return values;},args.toArray());
    }
    public long missingResolutionTimes(Instant endExclusive) {
        // A timeless terminal row created before the interval end could belong to this period. Do not invent zeros.
        return jdbc.queryForObject("SELECT COUNT(*) FROM reports WHERE state IN ('RESOLVED','DISMISSED') AND reviewed_at IS NULL AND created_at < CAST(? AS DATETIME(6))",
                Long.class,UTC.format(endExclusive));
    }
}
