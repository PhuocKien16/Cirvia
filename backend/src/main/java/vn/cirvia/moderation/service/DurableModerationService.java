package vn.cirvia.moderation.service;

import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.task.TaskExecutor;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import vn.cirvia.posts.service.PostModerationSourceService;
import vn.cirvia.comments.service.CommentModerationSourceService;
import vn.cirvia.moderation.*;
import vn.cirvia.moderation.config.ModerationProperties;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import static vn.cirvia.moderation.ModerationAnalysis.TargetType;

@Service
public class DurableModerationService {
    private static final Logger log=LoggerFactory.getLogger(DurableModerationService.class);
    private final ModerationHistoryRepository history;
    private final ModerationProperties properties;
    private final ModerationPolicy policy;
    private final ModerationProvider provider;
    private final TaskExecutor executor;
    private final PostModerationSourceService posts;
    private final CommentModerationSourceService comments;
    private final Set<Long> pending=ConcurrentHashMap.newKeySet();
    private record PendingWrite(vn.cirvia.moderation.repository.ModerationHistoryRepository.Job job,
            ModerationProvider.Result result,ModerationAnalysis.Decision decision) {}
    // Keeps only genuine provider outputs, never source text. A slot is reserved BEFORE provider I/O.
    private final Map<Long,PendingWrite> pendingWrites=new ConcurrentHashMap<>();
    private final Semaphore resultSlots;
    public DurableModerationService(ModerationHistoryRepository history,ModerationProperties properties,
            ModerationPolicy policy,ModerationProvider provider,@Qualifier("moderationExecutor") TaskExecutor executor,
            PostModerationSourceService posts,CommentModerationSourceService comments) {
        this.history=history;this.properties=properties;this.policy=policy;this.provider=provider;
        this.executor=executor;this.posts=posts;this.comments=comments;
        this.resultSlots=new Semaphore(properties.workers()+properties.queueCapacity());
    }
    public boolean available() { return "READY".equals(history.readiness()); }
    public long register(TargetType type,long id,String text) { return history.register(type,id,text,properties,policy.identity()); }
    public Optional<ModerationContent> source(TargetType type,long id) { return type==TargetType.POST?posts.snapshot(id):comments.snapshot(id); }
    public int pendingCount() { return pending.size(); }
    public int persistencePendingCount() { return pendingWrites.size(); }
    public boolean persistencePending(long id) { return pendingWrites.containsKey(id); }
    public void submit(long id) {
        if(!pending.add(id))return;
        try {
            executor.execute(()->{
                try { analyze(id); }
                catch(RuntimeException failure) { log.warn("moderation_job_deferred job={} reason=WORKER_OR_STORAGE_FAILURE",id); }
                finally { pending.remove(id); }
            });
        } catch(RuntimeException saturated) { pending.remove(id); /* QUEUED stays durable for dispatcher recovery. */ }
    }
    private void analyze(long id) {
        if(pendingWrites.containsKey(id)) { persist(pendingWrites.get(id));return; }
        if(!resultSlots.tryAcquire())return; // The durable queue remains the recovery source.
        boolean retained=false;
        try {
        var claimed=history.claim(id);if(claimed.isEmpty())return;
        var job=claimed.get();var content=source(job.type(),job.targetId());
        if(content.isEmpty()||!content.get().available()||content.get().text()==null
                ||!ModerationEngine.fingerprint(content.get().text()).equals(job.fingerprint())
                ||!job.model().equals(properties.model())||!job.ruleVersion().equals(policy.identity())
                ||!job.redactionVersion().equals(TextRedactor.VERSION)) { history.supersede(job);return; }
        ModerationProvider.Result result;
        try {
            result=!properties.enabled()?ModerationProvider.Result.unavailable("DISABLED",0)
                    :properties.apiKey()==null||properties.apiKey().isBlank()?ModerationProvider.Result.unavailable("MISSING_API_KEY",0)
                    :Objects.requireNonNull(provider.analyze(content.get().text()));
        } catch(RuntimeException failure) { result=ModerationProvider.Result.failure(ModerationProvider.Status.FAILED,"PROVIDER_FAILURE",0); }
        var write=new PendingWrite(job,result,policy.evaluate(result));
        pendingWrites.put(id,write);retained=true;
        persist(write);
        } finally { if(!retained)resultSlots.release(); }
    }
    private void persist(PendingWrite write) {
        try {
            boolean saved=history.complete(write.job(),write.result(),write.decision(),properties);
            if(pendingWrites.remove(write.job().id(),write))resultSlots.release();
            if(saved)log.info("moderation_persisted job={} status={} error={}",write.job().id(),write.result().analysisStatus(),write.result().errorCode());
            else log.warn("moderation_result_obsolete job={} reason=CLAIM_CHANGED",write.job().id());
        } catch(RuntimeException storageFailure) {
            log.warn("moderation_persistence_pending job={} reason=STORAGE_WRITE_FAILED",write.job().id());
        }
    }
    @Scheduled(fixedDelayString="${app.moderation.dispatch-delay-ms:5000}",initialDelayString="${app.moderation.dispatch-delay-ms:5000}")
    public void recoverQueuedJobs() {
        if(!available())return;
        try {
            // Retry the SAME result first. No second provider charge for an in-process DB outage.
            for(long id:pendingWrites.keySet())submit(id);
            for(long id:history.due(Math.min(properties.queueCapacity(),32)))submit(id);
        }
        catch(RuntimeException failure) { log.warn("moderation_dispatch_deferred reason=STORAGE_UNAVAILABLE"); }
    }
}
