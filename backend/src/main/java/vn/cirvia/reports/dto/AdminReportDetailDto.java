package vn.cirvia.reports.dto;

import vn.cirvia.posts.entity.PostVisibility;

public record AdminReportDetailDto(ReportResponseDto report, Long targetPostId,
        PostVisibility targetVisibility, String targetText) { }
