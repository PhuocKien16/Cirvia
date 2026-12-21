package vn.cirvia.moderation;

import java.util.Optional;
import org.junit.jupiter.api.Test;
import vn.cirvia.comments.service.CommentModerationSourceService;
import vn.cirvia.posts.service.PostModerationSourceService;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.service.DurableModerationService;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;
import static vn.cirvia.moderation.ModerationAnalysis.*;

class DurableModerationFailureTest {
    @Test void disabledAndMissingKeyAreRecordedWithoutCallingOpenAi() {
        for(String code:new String[]{"DISABLED","MISSING_API_KEY"}) {
            var props=properties(!code.equals("DISABLED"),code.equals("MISSING_API_KEY")?"":TEST_KEY,1);
            var history=mock(ModerationHistoryRepository.class);var provider=mock(ModerationProvider.class);
            var posts=mock(PostModerationSourceService.class);var comments=mock(CommentModerationSourceService.class);
            var policy=new ModerationPolicy(props);
            var job=new ModerationHistoryRepository.Job(1,TargetType.POST,2,ModerationEngine.fingerprint("text"),props.model(),policy.identity(),TextRedactor.VERSION,"PROCESSING",1);
            when(history.claim(1)).thenReturn(Optional.of(job));
            when(posts.snapshot(2)).thenReturn(Optional.of(new ModerationContent(TargetType.POST,2,2,3,"Fixture","text",PostVisibility.PUBLISHED,ModerationContent.Availability.AVAILABLE)));
            var pipeline=new DurableModerationService(history,props,policy,provider,Runnable::run,posts,comments);
            pipeline.submit(1);verifyNoInteractions(provider);
            var result=org.mockito.ArgumentCaptor.forClass(ModerationProvider.Result.class);
            verify(history).complete(eq(job),result.capture(),any(),eq(props));
            assertEquals(code,result.getValue().errorCode());assertEquals(0,result.getValue().attempts());
            assertNull(result.getValue().providerFlagged());assertEquals(0,pipeline.pendingCount());
        }
    }
    @Test void unexpectedProviderExceptionHasSafeFailureCodeAndNoEnforcement() {
        var props=properties(true,TEST_KEY,1);var history=mock(ModerationHistoryRepository.class);
        var provider=mock(ModerationProvider.class);var posts=mock(PostModerationSourceService.class);var comments=mock(CommentModerationSourceService.class);
        var policy=new ModerationPolicy(props);
        var job=new ModerationHistoryRepository.Job(1,TargetType.POST,2,ModerationEngine.fingerprint("text"),props.model(),policy.identity(),TextRedactor.VERSION,"PROCESSING",1);
        when(history.claim(1)).thenReturn(Optional.of(job));when(posts.snapshot(2)).thenReturn(Optional.of(new ModerationContent(TargetType.POST,2,2,3,"Fixture","text",PostVisibility.PUBLISHED,ModerationContent.Availability.AVAILABLE)));
        when(provider.analyze("text")).thenThrow(new IllegalStateException("sensitive provider detail"));
        var pipeline=new DurableModerationService(history,props,policy,provider,Runnable::run,posts,comments);
        assertDoesNotThrow(()->pipeline.submit(1));
        var result=org.mockito.ArgumentCaptor.forClass(ModerationProvider.Result.class);var decision=org.mockito.ArgumentCaptor.forClass(Decision.class);
        verify(history).complete(eq(job),result.capture(),decision.capture(),eq(props));assertEquals("PROVIDER_FAILURE",result.getValue().errorCode());
        assertNull(decision.getValue().priorityLevel());assertNull(decision.getValue().riskPriorityScore());
    }
}
