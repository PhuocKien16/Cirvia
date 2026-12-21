package vn.cirvia.moderation;

import java.time.Instant;
import java.util.Optional;
import java.util.stream.Stream;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.service.AdminModerationService;
import vn.cirvia.moderation.service.DurableModerationService;
import vn.cirvia.posts.entity.PostVisibility;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static vn.cirvia.moderation.ModerationAnalysis.TargetType;
import static vn.cirvia.moderation.ModerationContent.Availability;
import static vn.cirvia.moderation.ModerationTestSupport.*;
import static vn.cirvia.moderation.service.AdminModerationService.SourceState;

class ModerationSourceStateTest {
    record Scenario(TargetType type,PostVisibility visibility,Availability availability,String text,String jobStatus,SourceState expected) {}
    static Stream<Scenario> states() {
        return Stream.of(
                new Scenario(TargetType.POST,PostVisibility.PUBLISHED,Availability.AVAILABLE,"original","COMPLETED",SourceState.CURRENT),
                new Scenario(TargetType.POST,PostVisibility.HIDDEN,Availability.AVAILABLE,"original","COMPLETED",SourceState.CURRENT),
                new Scenario(TargetType.POST,PostVisibility.PUBLISHED,Availability.AVAILABLE,"edited","SUPERSEDED",SourceState.EDITED),
                new Scenario(TargetType.POST,PostVisibility.DELETED,Availability.DELETED,"must not expose deleted text","COMPLETED",SourceState.DELETED),
                new Scenario(TargetType.COMMENT,PostVisibility.PUBLISHED,Availability.PARENT_DELETED,"must not expose orphaned text","COMPLETED",SourceState.PARENT_DELETED),
                new Scenario(TargetType.POST,null,null,null,"COMPLETED",SourceState.UNAVAILABLE),
                new Scenario(TargetType.POST,PostVisibility.PUBLISHED,Availability.AVAILABLE,"original","SUPERSEDED",SourceState.ANALYSIS_SUPERSEDED));
    }
    @ParameterizedTest @MethodSource("states")
    void returnsPreciseStateWithoutExposingUnavailableTextOrChangingProviderScores(Scenario s) {
        var history=mock(ModerationHistoryRepository.class);var pipeline=mock(DurableModerationService.class);
        var props=properties(true,TEST_KEY,1);var policy=new ModerationPolicy(props);var provider=classification(false,"");
        var job=new ModerationHistoryRepository.Job(1,s.type(),10,ModerationEngine.fingerprint("original"),props.model(),policy.identity(),TextRedactor.VERSION,s.jobStatus(),1);
        var stored=new ModerationHistoryRepository.Stored(1,job,provider,policy.evaluate(provider),Instant.now(),Instant.now().plusSeconds(60));
        when(history.readiness()).thenReturn("READY");when(history.detail(1)).thenReturn(Optional.of(stored));
        when(pipeline.source(s.type(),10)).thenReturn(s.availability()==null?Optional.empty():Optional.of(new ModerationContent(s.type(),10,10,3,"Fixture",s.text(),s.visibility(),s.availability())));
        var result=new AdminModerationService(history,pipeline,props,policy).detail("1");
        assertEquals(s.expected(),result.analysis().sourceState());
        assertEquals(s.expected()==SourceState.CURRENT,result.analysis().sourceCurrent());
        if(s.expected()==SourceState.CURRENT)assertEquals("original",result.contentText());
        else {assertNull(result.contentText());assertNull(result.analysis().excerpt());}
        assertEquals(provider.categoryScores(),result.categoryScores());assertEquals(provider.categoryFlags(),result.categoryFlags());
        assertNull(result.analysis().riskPriorityScore());
        assertFalse(result.toString().contains(TEST_KEY));
    }
}
