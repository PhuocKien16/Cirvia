package vn.cirvia.reports.dto;

import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.policy.ReportSourcePolicy;

import java.time.Instant;

public class ReportResponseDto {

    private Long id;
    private Long reporterId;
    private String reporterDisplayName;
    private ReportTargetType targetType;
    private Long targetId;
    private String targetSnippet;
    private Long targetAuthorId;
    private String targetAuthorDisplayName;
    private ReportReason reason;
    private String detail;
    private ReportState state;
    private Long reviewedById;
    private Instant reviewedAt;
    private String resolutionNote;
    private Instant createdAt;

    public ReportResponseDto() {
    }

    public static ReportResponseDto fromEntity(Report report) {
        ReportResponseDto dto = new ReportResponseDto();
        dto.setId(report.getId());
        dto.setReporterId(report.getReporter().getId());
        dto.setReporterDisplayName(report.getReporter().getDisplayName());
        dto.setTargetType(report.getTargetType());

        if (report.getTargetType() == ReportTargetType.POST && report.getPost() != null) {
            dto.setTargetId(report.getPost().getId());
            dto.setTargetAuthorId(report.getPost().getAuthor().getId());
            dto.setTargetAuthorDisplayName(report.getPost().getAuthor().getDisplayName());
            String text = ReportSourcePolicy.availableText(report);
            dto.setTargetSnippet(text != null && text.length() > 80 ? text.substring(0, 80) + "..." : text);
        } else if (report.getTargetType() == ReportTargetType.COMMENT && report.getComment() != null) {
            dto.setTargetId(report.getComment().getId());
            dto.setTargetAuthorId(report.getComment().getAuthor().getId());
            dto.setTargetAuthorDisplayName(report.getComment().getAuthor().getDisplayName());
            String text = ReportSourcePolicy.availableText(report);
            dto.setTargetSnippet(text != null && text.length() > 80 ? text.substring(0, 80) + "..." : text);
        }

        dto.setReason(report.getReason());
        dto.setDetail(report.getDetail());
        dto.setState(report.getState());

        if (report.getReviewedBy() != null) {
            dto.setReviewedById(report.getReviewedBy().getId());
        }
        dto.setReviewedAt(report.getReviewedAt());
        dto.setResolutionNote(report.getResolutionNote());
        dto.setCreatedAt(report.getCreatedAt());

        return dto;
    }

    // Getters and Setters
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getReporterId() {
        return reporterId;
    }

    public void setReporterId(Long reporterId) {
        this.reporterId = reporterId;
    }

    public String getReporterDisplayName() {
        return reporterDisplayName;
    }

    public void setReporterDisplayName(String reporterDisplayName) {
        this.reporterDisplayName = reporterDisplayName;
    }

    public ReportTargetType getTargetType() {
        return targetType;
    }

    public void setTargetType(ReportTargetType targetType) {
        this.targetType = targetType;
    }

    public Long getTargetId() {
        return targetId;
    }

    public void setTargetId(Long targetId) {
        this.targetId = targetId;
    }

    public String getTargetSnippet() {
        return targetSnippet;
    }

    public void setTargetSnippet(String targetSnippet) {
        this.targetSnippet = targetSnippet;
    }

    public Long getTargetAuthorId() {
        return targetAuthorId;
    }

    public void setTargetAuthorId(Long targetAuthorId) {
        this.targetAuthorId = targetAuthorId;
    }

    public String getTargetAuthorDisplayName() {
        return targetAuthorDisplayName;
    }

    public void setTargetAuthorDisplayName(String targetAuthorDisplayName) {
        this.targetAuthorDisplayName = targetAuthorDisplayName;
    }

    public ReportReason getReason() {
        return reason;
    }

    public void setReason(ReportReason reason) {
        this.reason = reason;
    }

    public String getDetail() {
        return detail;
    }

    public void setDetail(String detail) {
        this.detail = detail;
    }

    public ReportState getState() {
        return state;
    }

    public void setState(ReportState state) {
        this.state = state;
    }

    public Long getReviewedById() {
        return reviewedById;
    }

    public void setReviewedById(Long reviewedById) {
        this.reviewedById = reviewedById;
    }

    public Instant getReviewedAt() {
        return reviewedAt;
    }

    public void setReviewedAt(Instant reviewedAt) {
        this.reviewedAt = reviewedAt;
    }

    public String getResolutionNote() {
        return resolutionNote;
    }

    public void setResolutionNote(String resolutionNote) {
        this.resolutionNote = resolutionNote;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }
}

