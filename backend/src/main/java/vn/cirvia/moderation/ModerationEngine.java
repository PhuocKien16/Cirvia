package vn.cirvia.moderation;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.task.TaskExecutor;
import vn.cirvia.moderation.config.ModerationProperties;
import static vn.cirvia.moderation.ModerationAnalysis.*;

/** Bounded, explicitly non-durable observe-only processing until the history/outbox schema is approved. */
public final class ModerationEngine {
    private static final Logger log = LoggerFactory.getLogger(ModerationEngine.class);
    private final ModerationProperties properties;
    private final ModerationProvider provider;
    private final ModerationPolicy policy;
    private final TaskExecutor executor;
    private final Clock clock;
    private final AtomicLong sequence = new AtomicLong();
    private final Set<Key> pending = ConcurrentHashMap.newKeySet();
    private final Map<Key, Entry> observations = new LinkedHashMap<>(16, .75f, true);

    public ModerationEngine(ModerationProperties properties, ModerationProvider provider, ModerationPolicy policy,
                            TaskExecutor executor, Clock clock) {
        this.properties = properties; this.provider = provider; this.policy = policy; this.executor = executor; this.clock = clock;
    }
    public void submit(TargetType type, long id, String persistedText) {
        if (type == null || id < 1 || persistedText == null || persistedText.isBlank() || persistedText.length() > 3000) return;
        Key key = key(type, id, persistedText);
        if (lookup(key).isPresent() || !pending.add(key)) return;
        // Recheck after claiming to close the completion/claim race.
        if (lookup(key).isPresent()) { pending.remove(key); return; }
        if (!properties.enabled()) {
            record(key, ModerationProvider.Result.unavailable("DISABLED", 0)); pending.remove(key); return;
        }
        try {
            executor.execute(() -> {
                try { record(key, Objects.requireNonNull(provider.analyze(persistedText))); }
                catch (RuntimeException failure) { record(key, ModerationProvider.Result.failure(ModerationProvider.Status.FAILED, "PROVIDER_FAILURE", 0)); }
                finally { pending.remove(key); }
            });
        } catch (RuntimeException rejected) {
            pending.remove(key); record(key, ModerationProvider.Result.unavailable("WORKER_UNAVAILABLE", 0));
        }
    }
    public Optional<ModerationAnalysis> find(TargetType type, long id, String currentText) {
        return lookup(key(type, id, currentText));
    }
    public int pendingCount() { return pending.size(); }
    private Key key(TargetType type, long id, String text) {
        return new Key(type, id, fingerprint(text), properties.model(), policy.identity(), TextRedactor.VERSION);
    }
    public static String fingerprint(String text) {
        try { return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8))); }
        catch (NoSuchAlgorithmException impossible) { throw new IllegalStateException("SHA-256 unavailable"); }
    }
    private synchronized Optional<ModerationAnalysis> lookup(Key key) {
        Entry entry = observations.get(key);
        if (entry == null) return Optional.empty();
        if (!clock.instant().isBefore(entry.expiresAt())) { observations.remove(key); return Optional.empty(); }
        return Optional.of(entry.analysis());
    }
    private void record(Key key, ModerationProvider.Result result) {
        Instant now = clock.instant();
        var analysis = new ModerationAnalysis(sequence.incrementAndGet(), key.type(), key.id(), key.fingerprint(), result,
                policy.evaluate(result), now, StorageStatus.IN_MEMORY_ONLY);
        synchronized (this) {
            observations.put(key, new Entry(analysis, now.plus(result.analysisStatus() == ModerationProvider.Status.COMPLETED
                    ? properties.cacheTtl() : properties.failureCooldown())));
            while (observations.size() > properties.cacheEntries()) observations.remove(observations.keySet().iterator().next());
        }
        // No text, request/response body, user metadata, headers or exception message is logged.
        log.info("moderation_observed observation={} targetType={} targetId={} status={} error={} storage=IN_MEMORY_ONLY",
                analysis.observationId(), key.type(), key.id(), result.analysisStatus(), result.errorCode());
    }
    private record Key(TargetType type, long id, String fingerprint, String model, String policy, String redaction) {}
    private record Entry(ModerationAnalysis analysis, Instant expiresAt) {}
}
