package vn.cirvia.reports.controller;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.reports.dto.ReportResponseDto;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.service.ReportService;
import vn.cirvia.reports.service.AdminReportService;
import vn.cirvia.reports.dto.AdminReportDetailDto;
import vn.cirvia.reports.dto.ReviewReportRequest;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;

@RestController
@RequestMapping("/api/v1/admin/reports")
@PreAuthorize("hasRole('ADMIN')")
public class AdminReportController {

    private final ReportService reportService;
    private final AdminReportService adminReports;

    public AdminReportController(ReportService reportService, AdminReportService adminReports) {
        this.reportService = reportService;
        this.adminReports = adminReports;
    }

    @GetMapping
    public ResponseEntity<Page<ReportResponseDto>> getReports(
            @RequestParam(required = false) ReportState state,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        int cappedSize = Math.min(Math.max(size, 1), 50);
        PageRequest pageRequest = PageRequest.of(page, cappedSize, Sort.by("createdAt").descending());
        Page<ReportResponseDto> reports = reportService.getAdminReports(state, pageRequest);
        return ResponseEntity.ok(reports);
    }

    @GetMapping("/{id}")
    public AdminReportDetailDto detail(@PathVariable String id) { return adminReports.detail(id); }

    @PatchMapping("/{id}/review")
    public AdminReportDetailDto review(@PathVariable String id, @Valid @RequestBody ReviewReportRequest request,
            @AuthenticationPrincipal UserPrincipal principal) {
        return adminReports.review(id, principal.getId(), request);
    }
}

