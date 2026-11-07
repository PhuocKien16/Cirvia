package vn.cirvia.reports.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportTargetType;

public class CreateReportRequest {

    @NotNull(message = "Loại đối tượng báo cáo không được để trống (POST hoặc COMMENT)")
    private ReportTargetType targetType;

    @NotNull(message = "ID đối tượng báo cáo không được để trống")
    private Long targetId;

    @NotNull(message = "Lý do báo cáo không được để trống")
    private ReportReason reason;

    @Size(max = 1000, message = "Chi tiết báo cáo không vượt quá 1000 ký tự")
    private String detail;

    public CreateReportRequest() {
    }

    public CreateReportRequest(ReportTargetType targetType, Long targetId, ReportReason reason, String detail) {
        this.targetType = targetType;
        this.targetId = targetId;
        this.reason = reason;
        this.detail = detail;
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
}

