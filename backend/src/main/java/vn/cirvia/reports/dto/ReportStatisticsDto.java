package vn.cirvia.reports.dto;

import com.fasterxml.jackson.annotation.JsonProperty;

public record ReportStatisticsDto(
        long total,
        @JsonProperty("PENDING") long pending,
        @JsonProperty("REVIEWED") long reviewed,
        @JsonProperty("RESOLVED") long resolved,
        @JsonProperty("DISMISSED") long dismissed,
        TargetDistribution byTargetType) {

    public record TargetDistribution(
            @JsonProperty("POST") long post,
            @JsonProperty("COMMENT") long comment) {
    }
}
