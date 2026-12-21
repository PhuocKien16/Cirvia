package vn.cirvia.dashboard;

import java.time.*;
import java.time.format.DateTimeFormatter;
import java.time.format.ResolverStyle;
import java.util.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.dashboard.DashboardActivity.*;
import vn.cirvia.dashboard.DashboardActivity.Period;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class DashboardActivityService {
    public static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private final DashboardActivityRepository repository;
    private final Clock clock;
    @org.springframework.beans.factory.annotation.Autowired
    public DashboardActivityService(DashboardActivityRepository repository) { this(repository, Clock.systemUTC()); }
    DashboardActivityService(DashboardActivityRepository repository, Clock clock) { this.repository=repository; this.clock=clock; }

    public Period period(String modeValue, String periodValue) {
        try {
            Mode mode = Mode.valueOf(modeValue == null ? "DAY" : modeValue);
            LocalDate today = LocalDate.now(clock.withZone(ZONE));
            LocalDate first;
            if (periodValue == null) first = switch(mode) {
                case DAY -> today;
                case MONTH -> today.withDayOfMonth(1);
                case YEAR -> today.withDayOfYear(1);
            };
            else first = switch(mode) {
                case DAY -> { if (!periodValue.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}")) throw new IllegalArgumentException();
                    yield LocalDate.parse(periodValue, DateTimeFormatter.ISO_LOCAL_DATE.withResolverStyle(ResolverStyle.STRICT)); }
                case MONTH -> { if (!periodValue.matches("[0-9]{4}-[0-9]{2}")) throw new IllegalArgumentException();
                    yield YearMonth.parse(periodValue).atDay(1); }
                case YEAR -> { if (!periodValue.matches("[0-9]{4}")) throw new IllegalArgumentException();
                    yield Year.of(Integer.parseInt(periodValue)).atDay(1); }
            };
            // Query boundaries fit MySQL DATETIME; future periods are valid even when no records exist.
            if (first.getYear() < 1971 || first.getYear() > 9998) throw new IllegalArgumentException();
            var start = first.atStartOfDay(ZONE);
            var end = (switch(mode) { case DAY -> first.plusDays(1); case MONTH -> first.plusMonths(1); case YEAR -> first.plusYears(1); }).atStartOfDay(ZONE);
            List<Window> windows = new ArrayList<>();
            for (var cursor=start; cursor.isBefore(end); ) {
                var next = switch(mode) { case DAY -> cursor.plusHours(1); case MONTH -> cursor.plusDays(1); case YEAR -> cursor.plusMonths(1); };
                String label = switch(mode) { case DAY -> cursor.format(DateTimeFormatter.ofPattern("HH:mm"));
                    case MONTH -> cursor.format(DateTimeFormatter.ofPattern("dd/MM")); case YEAR -> cursor.format(DateTimeFormatter.ofPattern("MM/yyyy")); };
                windows.add(new Window(windows.size(), cursor.toInstant(), next.toInstant(), label)); cursor=next;
            }
            return new Period(mode,ZONE.getId(),start.toInstant(),end.toInstant(),
                    switch(mode) {case DAY -> "HOUR"; case MONTH -> "DAY"; case YEAR -> "MONTH";},List.copyOf(windows));
        } catch (IllegalArgumentException | DateTimeException invalid) {
            throw new BadRequestException("Chọn DAY/ngày yyyy-MM-dd, MONTH/tháng yyyy-MM hoặc YEAR/năm yyyy trong khoảng 1971–9998.");
        }
    }

    @Transactional(readOnly=true, isolation=org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    public Response activity(String mode, String selectedPeriod) {
        Period period=period(mode,selectedPeriod);
        var posts=repository.aggregate(period, DashboardActivityRepository.Metric.POSTS);
        var reports=repository.aggregate(period, DashboardActivityRepository.Metric.REPORTS);
        var resolved=repository.aggregate(period, DashboardActivityRepository.Metric.RESOLVED);
        long missing=repository.missingResolutionTimes(period.endExclusive());
        var buckets=period.windows().stream().map(w -> new Bucket(w.start(),w.label(),posts.getOrDefault(w.index(),0L),
            reports.getOrDefault(w.index(),0L),missing==0?resolved.getOrDefault(w.index(),0L):null)).toList();
        return new Response(period.mode(),period.timezone(),period.startInclusive(),period.endExclusive(),
            period.granularity(),missing==0,missing,buckets);
    }
}
