package vn.cirvia.stories.service;

import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.*;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.chat.media.PrivateMediaFacade;
import vn.cirvia.chat.service.ChatStoryReferenceService;
import vn.cirvia.stories.repository.*;
import vn.cirvia.users.service.UserLockService;

@Service
public class StoryCleanupService {
    private final StoryRepository stories;
    private final StoryUploadRepository uploads;
    private final StoryViewRepository views;
    private final PrivateMediaFacade files;
    private final ChatStoryReferenceService references;
    private final UserLockService users;
    private final StoryClock clock;
    private final TransactionTemplate tx;
    private final boolean enabled;
    public StoryCleanupService(StoryRepository stories,StoryUploadRepository uploads,StoryViewRepository views,PrivateMediaFacade files,
            ChatStoryReferenceService references,UserLockService users,StoryClock clock,PlatformTransactionManager manager,@Value("${app.stories.cleanup-enabled:true}") boolean enabled) {
        this.stories=stories; this.uploads=uploads; this.views=views; this.files=files; this.references=references;
        this.users=users; this.clock=clock; this.enabled=enabled;
        tx=new TransactionTemplate(manager); tx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
    }
    @Scheduled(fixedDelayString="${app.stories.cleanup-delay-ms:60000}",initialDelayString="${app.stories.cleanup-delay-ms:60000}")
    public void scheduled() { if (enabled) cleanup(); }
    public void cleanup() {
        var now=clock.now(); var page=PageRequest.of(0,100);
        for (long id:tx.execute(status -> stories.cleanupCandidates(now,now.minus(Duration.ofDays(30)),page))) {
            try { tx.executeWithoutResult(status -> {
                var owner=stories.author(id); if (owner.isEmpty()) return;
                users.lockUser(owner.get(),false); var story=stories.lock(id).orElse(null);
                if (story==null || (story.getDeletedAt()==null && story.getExpiresAt().isAfter(clock.now()))) return;
                var upload=uploads.lock(story.getUploadId()).orElseThrow(StoryFailure::missing);
                if (!files.discard(upload.getStorageKey())) return; // retain key, retry; never report a failed delete as success
                upload.setStorageKey(null); upload.setUploadStatus("EXPIRED"); upload.setExpiresAt(clock.now()); upload.setUploadLeaseUntil(null); upload.setUpdatedAt(clock.now());
                var removedAt=story.getDeletedAt()==null?story.getExpiresAt():story.getDeletedAt();
                if (!removedAt.isAfter(clock.now().minus(Duration.ofDays(30)))) {
                    references.release(id); views.removeStory(id); stories.delete(story); stories.flush(); uploads.delete(upload);
                }
            }); } catch (RuntimeException ignored) { /* bounded retry, no private details in logs */ }
        }
        for (long id:tx.execute(status -> uploads.expired(clock.now(),clock.now().minus(Duration.ofHours(24)),page))) {
            try { tx.executeWithoutResult(status -> {
                var candidate=uploads.findById(id).orElse(null); if (candidate==null) return;
                users.lockUser(candidate.getUploaderId(),false); var upload=uploads.lock(id).orElse(null);
                if (upload==null || upload.getUploadStatus().equals("ATTACHED") || upload.getExpiresAt()==null || upload.getExpiresAt().isAfter(clock.now())
                        || (upload.getUploadLeaseUntil()!=null && upload.getUploadLeaseUntil().isAfter(clock.now()))) return;
                upload.setUploadStatus("EXPIRED"); upload.setUploadVersion(Math.addExact(upload.getUploadVersion(),1)); upload.setUploadLeaseUntil(null);
                if (!files.discard(upload.getStorageKey())) return;
                upload.setStorageKey(null); upload.setUpdatedAt(clock.now());
                if (!upload.getCreatedAt().isAfter(clock.now().minus(Duration.ofHours(24)))) uploads.delete(upload);
            }); } catch (RuntimeException ignored) { /* preserve row/key until deletion succeeds */ }
        }
    }
}
