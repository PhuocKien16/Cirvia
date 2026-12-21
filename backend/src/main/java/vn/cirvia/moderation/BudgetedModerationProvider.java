package vn.cirvia.moderation;

import java.time.Clock;
import java.util.ArrayDeque;
import java.util.concurrent.Semaphore;

/** Shared, process-local admission budget for automatic analysis and Test Lab.
 * Each admitted analysis still has the existing maximum of two HTTP attempts. */
public final class BudgetedModerationProvider implements ModerationProvider {
    private final ModerationProvider delegate;
    private final Clock clock;
    private final int perMinute,perHour;
    private final Semaphore concurrent=new Semaphore(2);
    private final ArrayDeque<Long> admissions=new ArrayDeque<>();
    public BudgetedModerationProvider(ModerationProvider delegate,Clock clock,int perMinute,int perHour) {
        if(perMinute<1||perMinute>60||perHour<perMinute||perHour>1000)throw new IllegalArgumentException("MODERATION_BUDGET_INVALID");
        this.delegate=delegate;this.clock=clock;this.perMinute=perMinute;this.perHour=perHour;
    }
    @Override public Result analyze(String text) {
        if(!concurrent.tryAcquire())return Result.unavailable("CIRVIA_RATE_LIMITED",0);
        try {
            synchronized(admissions) {
                long now=clock.millis();
                while(!admissions.isEmpty()&&admissions.peekFirst()<=now-3_600_000)admissions.removeFirst();
                long minute=admissions.stream().filter(t->t>now-60_000).count();
                if(admissions.size()>=perHour||minute>=perMinute)return Result.unavailable("CIRVIA_RATE_LIMITED",0);
                admissions.addLast(now);
            }
            return delegate.analyze(text);
        } finally { concurrent.release(); }
    }
}
