package vn.cirvia.moderation;

import java.time.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import static org.junit.jupiter.api.Assertions.*;
import static vn.cirvia.moderation.ModerationAnalysis.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@ExtendWith(OutputCaptureExtension.class)
class ModerationEngineTest {
    @Test void coalescesPendingAndReusesCompletedUnchangedText() {
        var jobs = new ArrayList<Runnable>(); var calls = new AtomicInteger(); var props = properties(true, TEST_KEY, 1);
        var engine = new ModerationEngine(props, text -> { calls.incrementAndGet(); return classification(false, ""); },
                new ModerationPolicy(props), jobs::add, Clock.systemUTC());
        engine.submit(TargetType.POST, 1, "Nội dung gốc"); engine.submit(TargetType.POST, 1, "Nội dung gốc");
        assertEquals(1, jobs.size()); assertEquals(1, engine.pendingCount()); assertTrue(engine.find(TargetType.POST, 1, "Nội dung gốc").isEmpty());
        jobs.remove(0).run(); engine.submit(TargetType.POST, 1, "Nội dung gốc");
        assertEquals(1, calls.get()); assertTrue(jobs.isEmpty()); assertEquals(0, engine.pendingCount());
        assertEquals(StorageStatus.IN_MEMORY_ONLY, engine.find(TargetType.POST, 1, "Nội dung gốc").orElseThrow().storageStatus());
    }
    @Test void changedTextAndTargetTypesNeverReuseAnOldClassification() {
        var jobs = new ArrayList<Runnable>(); var props = properties(true, TEST_KEY, 1);
        var engine = new ModerationEngine(props, text -> classification(text.contains("mới"), text.contains("mới") ? "harassment" : ""),
                new ModerationPolicy(props), jobs::add, Clock.systemUTC());
        engine.submit(TargetType.POST, 1, "Nội dung gốc"); engine.submit(TargetType.POST, 1, "Nội dung mới");
        engine.submit(TargetType.COMMENT, 1, "Nội dung gốc"); assertEquals(3, jobs.size());
        jobs.get(0).run(); assertTrue(engine.find(TargetType.POST, 1, "Nội dung mới").isEmpty());
        jobs.get(1).run(); jobs.get(2).run();
        assertEquals(RecommendedAction.ALLOW, engine.find(TargetType.POST, 1, "Nội dung gốc").orElseThrow().decision().recommendedAction());
        assertEquals(RecommendedAction.REVIEW, engine.find(TargetType.POST, 1, "Nội dung mới").orElseThrow().decision().recommendedAction());
        assertNotEquals(engine.find(TargetType.POST, 1, "Nội dung gốc").orElseThrow().observationId(),
                engine.find(TargetType.COMMENT, 1, "Nội dung gốc").orElseThrow().observationId());
    }
    @Test void failedResultsHaveCooldownAndCanRetryAfterItExpires() {
        var calls = new AtomicInteger(); var clock = new MutableClock(); var props = properties(true, TEST_KEY, 1);
        var engine = new ModerationEngine(props, text -> { calls.incrementAndGet(); return ModerationProvider.Result.unavailable("TIMEOUT", 1); },
                new ModerationPolicy(props), Runnable::run, clock);
        engine.submit(TargetType.POST, 1, "Nội dung"); engine.submit(TargetType.POST, 1, "Nội dung"); assertEquals(1, calls.get());
        assertNull(engine.find(TargetType.POST, 1, "Nội dung").orElseThrow().decision().recommendedAction());
        clock.now = clock.now.plusSeconds(31); engine.submit(TargetType.POST, 1, "Nội dung"); assertEquals(2, calls.get());
    }
    @Test void saturationIsRecordedWithoutCallingProviderOrThrowingIntoContentRequest() {
        var props = properties(true, TEST_KEY, 1); var calls = new AtomicInteger();
        var engine = new ModerationEngine(props, text -> { calls.incrementAndGet(); return classification(false, ""); }, new ModerationPolicy(props),
                job -> { throw new org.springframework.core.task.TaskRejectedException("queue full"); }, Clock.systemUTC());
        assertDoesNotThrow(() -> engine.submit(TargetType.COMMENT, 2, "Nội dung"));
        var result = engine.find(TargetType.COMMENT, 2, "Nội dung").orElseThrow();
        assertEquals("WORKER_UNAVAILABLE", result.provider().errorCode()); assertNull(result.decision().recommendedAction());
        assertEquals(0, calls.get()); assertEquals(0, engine.pendingCount());
    }
    @Test void cacheIsBoundedAndExpiredResultsAreNotClaimedAsDurableHistory() {
        var clock = new MutableClock(); var props = properties(true, TEST_KEY, 1);
        var engine = new ModerationEngine(props, text -> classification(false, ""), new ModerationPolicy(props), Runnable::run, clock);
        for (int id = 1; id <= 4; id++) engine.submit(TargetType.POST, id, "Nội dung");
        assertTrue(engine.find(TargetType.POST, 1, "Nội dung").isEmpty()); assertTrue(engine.find(TargetType.POST, 4, "Nội dung").isPresent());
        clock.now = clock.now.plusSeconds(3601); assertTrue(engine.find(TargetType.POST, 4, "Nội dung").isEmpty());
    }
    @Test void disabledModeRecordsNotScannedWithoutWorkerOrProviderIo() {
        var props = properties(false, TEST_KEY, 1);
        var engine = new ModerationEngine(props, text -> { throw new AssertionError("Provider must not be called"); }, new ModerationPolicy(props),
                job -> { throw new AssertionError("Worker must not be used"); }, Clock.systemUTC());
        engine.submit(TargetType.POST, 1, "Nội dung");
        assertEquals("DISABLED", engine.find(TargetType.POST, 1, "Nội dung").orElseThrow().provider().errorCode());
    }
    @Test void unexpectedProviderExceptionDoesNotLeakTextOrSecret(CapturedOutput output) {
        var props = properties(true, TEST_KEY, 1); String text = "private-test-content-sentinel";
        var engine = new ModerationEngine(props, value -> { throw new IllegalStateException(TEST_KEY + value); }, new ModerationPolicy(props), Runnable::run, Clock.systemUTC());
        assertDoesNotThrow(() -> engine.submit(TargetType.POST, 1, text));
        var result = engine.find(TargetType.POST, 1, text).orElseThrow();
        assertEquals("PROVIDER_FAILURE", result.provider().errorCode()); assertNull(result.decision().recommendedAction());
        assertFalse(output.getAll().contains(TEST_KEY)); assertFalse(output.getAll().contains(text)); assertFalse(result.toString().contains(text));
    }
    private static class MutableClock extends Clock {
        Instant now = Instant.parse("2026-11-18T00:00:00Z");
        @Override public ZoneId getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }
    }
}
