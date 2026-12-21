package vn.cirvia.moderation;

import java.nio.file.Path;
import java.util.*;
import java.util.stream.*;
import com.fasterxml.jackson.databind.JsonNode;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.*;
import static org.junit.jupiter.api.Assertions.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

/** Engineering-labelled fixtures exercise Cirvia rules; NOT a provider accuracy benchmark. */
class ModerationVietnameseFixturesTest {
    static Stream<Arguments> fixtures()throws Exception {
        var data=JSON.readTree(Path.of("../docs/ai/fixtures/t31_8-vietnamese-synthetic.json").toFile());
        assertFalse(data.path("containsPersonalData").asBoolean());
        return StreamSupport.stream(data.path("cases").spliterator(),false).map(row->Arguments.of(row.path("id").asText(),row));
    }
    @ParameterizedTest(name="{0}") @MethodSource("fixtures")
    void actualVersionedRuleMatchesTheExplicitStubSignal(String id,JsonNode fixture) {
        var result=classification(fixture.path("stubFlagged").asBoolean(),fixture.path("stubCategory").asText());
        var decision=new ModerationPolicy(properties(true,TEST_KEY,1)).evaluate(result);
        assertEquals(fixture.path("expectedPriority").asText(),decision.priorityLevel().name());assertNull(decision.riskPriorityScore());
        assertEquals(fixture.path("stubFlagged").asBoolean()?"REVIEW":"ALLOW",decision.recommendedAction().name());
        assertFalse(fixture.path("text").asText().isBlank());assertTrue(fixture.path("text").asText().length()<=3000);
    }
}
