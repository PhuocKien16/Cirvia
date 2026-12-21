package vn.cirvia.dashboard;

import java.time.*;
import java.util.Map;
import org.junit.jupiter.api.Test;
import vn.cirvia.common.exception.BadRequestException;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class DashboardActivityServiceTest {
    final DashboardActivityRepository repository=mock(DashboardActivityRepository.class);
    final DashboardActivityService service=new DashboardActivityService(repository,Clock.fixed(Instant.parse("2026-12-31T18:00:00Z"),ZoneOffset.UTC));
    @Test void defaultCalendarUsesVietnamRatherThanHostOrUtcDate() {
        var day=service.period(null,null);
        assertEquals("2026-12-31T17:00:00Z",day.startInclusive().toString());
        assertEquals("2027-01-01T17:00:00Z",day.endExclusive().toString());
        assertEquals(24,day.windows().size());assertEquals("00:00",day.windows().get(0).label());
        assertEquals(1,service.period("MONTH",null).startInclusive().atZone(DashboardActivityService.ZONE).getMonthValue());
        assertEquals(2027,service.period("YEAR",null).startInclusive().atZone(DashboardActivityService.ZONE).getYear());
    }
    @Test void leapAndNonLeapMonthsAndYearBoundaryAreExact() {
        assertEquals(29,service.period("MONTH","2024-02").windows().size());
        assertEquals(28,service.period("MONTH","2100-02").windows().size());
        assertEquals("2024-02-29T17:00:00Z",service.period("MONTH","2024-02").endExclusive().toString());
        var year=service.period("YEAR","2026");assertEquals(12,year.windows().size());
        assertEquals("2026-12-31T17:00:00Z",year.endExclusive().toString());
        for(int i=1;i<year.windows().size();i++)assertEquals(year.windows().get(i-1).end(),year.windows().get(i).start());
    }
    @Test void rejectsCustomAndInvalidOrMismatchedPeriods() {
        for(String[] input:new String[][]{{"CUSTOM","2026"},{"day","2026-01-01"},{"DAY","2026-02-29"},{"DAY","2026-2-01"},{"MONTH","2026-13"},{"MONTH","2026-02-01"},{"YEAR","2026x"},{"YEAR","10000"},{"YEAR","0000"},{"DAY",""}})
            assertThrows(BadRequestException.class,()->service.period(input[0],input[1]));
    }
    @Test void fillsZerosButMarksUnreconstructableResolutionsUnavailable() {
        when(repository.aggregate(any(),any())).thenReturn(Map.of());
        when(repository.missingResolutionTimes(any())).thenReturn(1L);
        var response=service.activity("MONTH","2024-02");
        assertFalse(response.resolvedReportsComplete());assertEquals(29,response.buckets().size());
        assertTrue(response.buckets().stream().allMatch(b->b.newPosts()==0&&b.newReports()==0&&b.resolvedReports()==null));
        verify(repository,times(3)).aggregate(any(),any());
    }
}
