package vn.cirvia.moderation;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import vn.cirvia.moderation.ModerationAnalysis.TargetType;
import vn.cirvia.moderation.service.DurableModerationService;

@Service
public class ModerationTrigger {
    private static final Logger log = LoggerFactory.getLogger(ModerationTrigger.class);
    private final ModerationEngine engine;
    private final DurableModerationService durable;
    public ModerationTrigger(ModerationEngine engine, DurableModerationService durable) { this.engine = engine; this.durable = durable; }

    /** Called by content services, with an actual saved ID and its persisted text snapshot. */
    public void contentSaved(TargetType type, long id, String persistedText) {
        if (!TransactionSynchronizationManager.isSynchronizationActive() || !TransactionSynchronizationManager.isActualTransactionActive()) {
            log.warn("moderation_not_scheduled targetType={} targetId={} reason=NO_COMMIT_CONTEXT", type, id);
            return;
        }
        Long job = durable.available() ? durable.register(type, id, persistedText) : null;
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override public void afterCommit() {
                try { if (job != null) durable.submit(job); else engine.submit(type, id, persistedText); }
                catch (RuntimeException unavailable) {
                    // Content is already committed: never turn a successful create/edit into a 500.
                    log.warn("moderation_not_scheduled targetType={} targetId={} reason=SUBMISSION_FAILED", type, id);
                }
            }
        });
    }
}
