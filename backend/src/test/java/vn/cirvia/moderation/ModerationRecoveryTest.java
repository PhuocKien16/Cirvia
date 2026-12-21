package vn.cirvia.moderation;

import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessResourceFailureException;
import vn.cirvia.comments.service.CommentModerationSourceService;
import vn.cirvia.posts.service.PostModerationSourceService;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.service.DurableModerationService;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;
import static vn.cirvia.moderation.ModerationAnalysis.*;

class ModerationRecoveryTest {
    @Test void realProviderOutputSurvivesWriteFailureAndRecoveryDoesNotCallProviderAgain() {
        var props=properties(true,TEST_KEY,1);var history=mock(ModerationHistoryRepository.class);var provider=mock(ModerationProvider.class);
        var posts=mock(PostModerationSourceService.class);var policy=new ModerationPolicy(props);
        var job=new ModerationHistoryRepository.Job(1,TargetType.POST,2,ModerationEngine.fingerprint("text"),props.model(),policy.identity(),TextRedactor.VERSION,"PROCESSING",1);
        when(history.claim(1)).thenReturn(Optional.of(job));when(history.readiness()).thenReturn("READY");
        when(posts.snapshot(2)).thenReturn(Optional.of(new ModerationContent(TargetType.POST,2,2,3,"Fixture","text",PostVisibility.PUBLISHED,ModerationContent.Availability.AVAILABLE)));
        var result=classification(true,"harassment");when(provider.analyze("text")).thenReturn(result);
        when(history.complete(eq(job),same(result),any(),eq(props))).thenThrow(new DataAccessResourceFailureException("synthetic database failure")).thenReturn(true);
        var pipeline=new DurableModerationService(history,props,policy,provider,Runnable::run,posts,mock(CommentModerationSourceService.class));
        pipeline.submit(1);assertEquals(1,pipeline.persistencePendingCount());
        pipeline.recoverQueuedJobs();assertEquals(0,pipeline.persistencePendingCount());assertEquals(0,pipeline.pendingCount());
        verify(provider,times(1)).analyze("text");verify(history,times(2)).complete(eq(job),same(result),any(),eq(props));
        verify(history,times(1)).claim(1);
    }
    @Test void staleClaimIsReleasedWithoutReportingPendingOrMakingAnotherProviderCall() {
        var props=properties(true,TEST_KEY,1);var history=mock(ModerationHistoryRepository.class);var provider=mock(ModerationProvider.class);
        var posts=mock(PostModerationSourceService.class);var policy=new ModerationPolicy(props);
        var job=new ModerationHistoryRepository.Job(1,TargetType.POST,2,ModerationEngine.fingerprint("text"),props.model(),policy.identity(),TextRedactor.VERSION,"PROCESSING",1);
        when(history.claim(1)).thenReturn(Optional.of(job));when(provider.analyze("text")).thenReturn(classification(false,""));
        when(posts.snapshot(2)).thenReturn(Optional.of(new ModerationContent(TargetType.POST,2,2,3,"Fixture","text",PostVisibility.PUBLISHED,ModerationContent.Availability.AVAILABLE)));
        var pipeline=new DurableModerationService(history,props,policy,provider,Runnable::run,posts,mock(CommentModerationSourceService.class));
        pipeline.submit(1);assertEquals(0,pipeline.persistencePendingCount());verify(provider).analyze("text");
    }
}
