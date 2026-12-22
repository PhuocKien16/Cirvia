package vn.cirvia.reports.service;

import java.time.Instant;
import java.util.EnumSet;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.common.exception.*;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.reports.dto.*;
import vn.cirvia.reports.entity.*;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.reports.policy.ReportSourcePolicy;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.service.UserLockService;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class AdminReportService {
    private final ReportRepository reports;
    private final UserLockService users;
    private final AdminAuditService audit;
    public AdminReportService(ReportRepository reports, UserLockService users) {
        this(reports, users, null);
    }
    @Autowired
    public AdminReportService(ReportRepository reports, UserLockService users, AdminAuditService audit) {
        this.reports = reports; this.users = users; this.audit = audit;
    }
    private long checkedId(String value) {
        try {
            long id = Long.parseLong(value);
            if (id < 1) throw new IllegalArgumentException();
            return id;
        } catch (IllegalArgumentException failure) {
            throw new BadRequestException("Mã báo cáo phải là số nguyên dương.");
        }
    }
    @Transactional(readOnly = true)
    public AdminReportDetailDto detail(String value) {
        return snapshot(reports.findById(checkedId(value))
                .orElseThrow(() -> new ResourceNotFoundException("Báo cáo không tồn tại.")));
    }
    @Transactional
    public AdminReportDetailDto review(String value, Long actorId, ReviewReportRequest request) {
        long id = checkedId(value);
        if (actorId == null) throw new ForbiddenException("Vui lòng đăng nhập bằng tài khoản quản trị.");
        var reviewer = users.lockUser(actorId, true);
        if (reviewer.getRole() != UserRole.ADMIN) throw new ForbiddenException("Tài khoản không có quyền quản trị.");
        var report = reports.lockForReview(id)
                .orElseThrow(() -> new ResourceNotFoundException("Báo cáo không tồn tại."));
        if (request.expectedState() == null || request.state() == null ||
                (request.resolutionNote() != null && request.resolutionNote().length() > 1000)) {
            throw new BadRequestException("Trạng thái và ghi chú xử lý không hợp lệ.");
        }
        if (report.getState() != request.expectedState()) {
            throw new ConflictException("Báo cáo đã được xử lý hoặc thay đổi. Dữ liệu mới sẽ được tải lại trước khi bạn tiếp tục.");
        }
        var allowed = switch (report.getState()) {
            case PENDING -> EnumSet.of(ReportState.REVIEWED, ReportState.DISMISSED);
            case REVIEWED -> EnumSet.of(ReportState.RESOLVED, ReportState.DISMISSED);
            default -> EnumSet.noneOf(ReportState.class);
        };
        if (!allowed.contains(request.state())) throw new BadRequestException("Không thể chuyển báo cáo sang trạng thái đã chọn.");
        boolean occupied = report.getTargetType() == ReportTargetType.POST && report.getPost() != null
                ? reports.existsByReporterIdAndPostIdAndState(report.getReporter().getId(), report.getPost().getId(), request.state())
                : report.getComment() != null && reports.existsByReporterIdAndCommentIdAndState(
                        report.getReporter().getId(), report.getComment().getId(), request.state());
        if (occupied) throw new ConflictException("Đã có báo cáo cùng người gửi và nội dung ở trạng thái này. Báo cáo hiện tại được giữ nguyên.");
        ReportState previousState = report.getState();
        Instant reviewedAt = Instant.now();
        report.setState(request.state());
        report.setReviewedBy(reviewer);
        report.setReviewedAt(reviewedAt);
        if (request.resolutionNote() != null) {
            String note = request.resolutionNote().trim();
            report.setResolutionNote(note.isEmpty() ? null : note);
        }
        // Flush inside this transaction: a database constraint race must roll back everything.
        reports.flush();
        if (audit != null) {
            String actionType = switch (request.state()) {
                case RESOLVED -> "REPORT_RESOLVE";
                case DISMISSED -> "REPORT_DISMISS";
                default -> "REPORT_REVIEW";
            };
            audit.record(new AuditRecordCommand(
                    actorId,
                    actionType,
                    "REPORT",
                    report.getId(),
                    previousState.name(),
                    request.state().name(),
                    report.getResolutionNote() != null ? report.getResolutionNote() : ("Chuyển trạng thái báo cáo sang " + request.state().name()),
                    "REPORT",
                    report.getId(),
                    null,
                    reviewedAt
            ));
        }
        return snapshot(report);
    }
    private AdminReportDetailDto snapshot(Report report) {
        Long postId = null;
        PostVisibility visibility = null;
        String text = ReportSourcePolicy.availableText(report);
        if (report.getTargetType() == ReportTargetType.POST && report.getPost() != null) {
            var post = report.getPost(); postId = post.getId(); visibility = post.getVisibility();
        } else if (report.getTargetType() == ReportTargetType.COMMENT && report.getComment() != null) {
            var comment = report.getComment(); postId = comment.getPost().getId(); visibility = comment.getVisibility();
        }
        return new AdminReportDetailDto(ReportResponseDto.fromEntity(report), postId, visibility, text);
    }
}
