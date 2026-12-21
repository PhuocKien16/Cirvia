package vn.cirvia.moderation;

import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import vn.cirvia.moderation.service.ModerationTestLabService;
import static vn.cirvia.moderation.ModerationTestSupport.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ModerationTestLabTest {
    private static final Instant NOW=Instant.parse("2026-11-20T00:00:00Z");
    private ModerationTestLabService lab(ModerationProvider provider,boolean enabled,String key) {
        var props=properties(enabled,key,1);return new ModerationTestLabService(provider,props,new ModerationPolicy(props),Clock.fixed(NOW,ZoneOffset.UTC));
    }
    private ModerationTestLabService.Request request(String text) {return new ModerationTestLabService.Request(UUID.randomUUID().toString(),text,true);}
    @Test void exactRequestReplayReturnsGenuineResultWithoutAnotherChargeAndChangedIntentConflicts() {
        var provider=mock(ModerationProvider.class);var result=classification(false,"");when(provider.analyze(anyString())).thenReturn(result);
        var service=lab(provider,true,TEST_KEY);var request=request("Hôm nay nhóm chăm sóc vườn cây.");
        var first=service.analyze(1L,request);assertSame(first,service.analyze(1L,request));assertSame(result,first.provider());assertFalse(first.persisted());assertTrue(first.sandbox());
        var conflict=assertThrows(ModerationTestLabService.LabFailure.class,()->service.analyze(1L,new ModerationTestLabService.Request(request.clientRequestId(),"Văn bản khác",true)));
        assertEquals(409,conflict.status());verify(provider,times(1)).analyze(request.text());
    }
    @Test void disabledMissingKeyAndThrownProviderErrorNeverProduceFakeSafeResult() {
        for(String code:List.of("DISABLED","MISSING_API_KEY","PROVIDER_FAILURE")) {
            var provider=mock(ModerationProvider.class);when(provider.analyze(anyString())).thenThrow(new IllegalStateException("sensitive upstream failure"));
            var service=lab(provider,!code.equals("DISABLED"),code.equals("MISSING_API_KEY")?"":TEST_KEY);
            var result=service.analyze(1L,request("Văn bản tổng hợp."));assertEquals(code,result.provider().errorCode());
            assertNull(result.decision().priorityLevel());assertNull(result.decision().riskPriorityScore());assertNull(result.provider().providerFlagged());
            if(!code.equals("PROVIDER_FAILURE"))verifyNoInteractions(provider);
        }
    }
    @Test void perAdminLimitDoesNotChargeReplaysAndActorScopesAreIndependent() {
        var provider=mock(ModerationProvider.class);when(provider.analyze(anyString())).thenReturn(classification(false,""));var service=lab(provider,true,TEST_KEY);
        var first=request("Bài thử đầu tiên.");service.analyze(1L,first);
        for(int i=0;i<5;i++)service.analyze(1L,request("Mẫu tổng hợp số "+i));
        assertNotNull(service.analyze(1L,first));
        assertEquals(429,assertThrows(ModerationTestLabService.LabFailure.class,()->service.analyze(1L,request("Mẫu thứ bảy"))).status());
        service.analyze(2L,first);verify(provider,times(7)).analyze(anyString());
    }
    @Test void concurrentReplayIsConflictRatherThanASecondProviderCall() throws Exception {
        var started=new CountDownLatch(1);var release=new CountDownLatch(1);var provider=mock(ModerationProvider.class);
        when(provider.analyze(anyString())).thenAnswer(call->{started.countDown();assertTrue(release.await(3,TimeUnit.SECONDS));return classification(false,"");});
        var service=lab(provider,true,TEST_KEY);var request=request("Mẫu đồng thời tổng hợp");var executor=Executors.newSingleThreadExecutor();
        try {
            var future=executor.submit(()->service.analyze(1L,request));assertTrue(started.await(2,TimeUnit.SECONDS));
            assertEquals("TEST_LAB_IN_PROGRESS",assertThrows(ModerationTestLabService.LabFailure.class,()->service.analyze(1L,request)).code());
            release.countDown();assertSame(future.get(3,TimeUnit.SECONDS),service.analyze(1L,request));verify(provider).analyze(request.text());
        } finally {release.countDown();executor.shutdownNow();}
    }
    @Test void invalidAndUnacknowledgedInputCannotReachProvider() {
        var provider=mock(ModerationProvider.class);var service=lab(provider,true,TEST_KEY);
        for(var request:List.of(new ModerationTestLabService.Request("invalid","text",true),new ModerationTestLabService.Request(UUID.randomUUID().toString(),"text",false),request("x".repeat(3001)),request(" ")))
            assertThrows(RuntimeException.class,()->service.analyze(1L,request));
        assertThrows(RuntimeException.class,()->service.analyze(null,request("text")));verifyNoInteractions(provider);
        assertFalse(request("secret text").toString().contains("secret text"));
    }
    @Test void sharedProviderBudgetEnforcesMinuteHourAndDoesNotInventAClassification() {
        var provider=mock(ModerationProvider.class);when(provider.analyze(anyString())).thenReturn(classification(false,""));
        var bounded=new BudgetedModerationProvider(provider,Clock.fixed(NOW,ZoneOffset.UTC),2,2);
        bounded.analyze("một");bounded.analyze("hai");var limited=bounded.analyze("ba");
        assertEquals("CIRVIA_RATE_LIMITED",limited.errorCode());assertNull(limited.providerFlagged());assertEquals(0,limited.attempts());verify(provider,times(2)).analyze(anyString());
    }
}
