package vn.cirvia.reports.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import vn.cirvia.reports.entity.ReportState;

public record ReviewReportRequest(@NotNull ReportState expectedState, @NotNull ReportState state,
        @Size(max = 1000) String resolutionNote) { }
