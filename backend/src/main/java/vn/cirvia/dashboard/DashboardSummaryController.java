package vn.cirvia.dashboard;

import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import vn.cirvia.dashboard.DashboardSummaryService.DashboardSummaryDto;

@RestController
@RequestMapping("/api/v1/admin/dashboard")
@PreAuthorize("hasRole('ADMIN')")
public class DashboardSummaryController {

    private final DashboardSummaryService summaryService;

    public DashboardSummaryController(DashboardSummaryService summaryService) {
        this.summaryService = summaryService;
    }

    @GetMapping("/summary")
    public DashboardSummaryDto summary(HttpServletResponse response) {
        response.setHeader("Cache-Control", "private, no-store");
        return summaryService.summary();
    }
}
