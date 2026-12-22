package vn.cirvia.reports.service;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.service.CommentReactionAccessService;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ConflictException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.service.PostReactionAccessService;
import vn.cirvia.reports.dto.CreateReportRequest;
import vn.cirvia.reports.dto.ReportResponseDto;
import vn.cirvia.reports.dto.ReportStatisticsDto;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.service.UserService;

import java.util.EnumMap;
import java.util.Locale;
import java.util.Map;

@Service
public class ReportService {

    private final ReportRepository reportRepository;
    private final PostReactionAccessService posts;
    private final CommentReactionAccessService comments;
    private final UserService users;

    public ReportService(ReportRepository reportRepository,
                         PostReactionAccessService posts,
                         CommentReactionAccessService comments,
                         UserService users) {
        this.reportRepository = reportRepository;
        this.posts = posts;this.comments = comments;this.users = users;
    }

    @Transactional
    public ReportResponseDto createReport(Long reporterId, CreateReportRequest request) {
        Post post = null;
        Comment comment = null;

        if (request.getTargetType() == ReportTargetType.POST) {
            post = posts.reportTarget(reporterId,request.getTargetId());

            if (post.getAuthor().getId().equals(reporterId)) {
                throw new BadRequestException("Bạn không thể tự báo cáo bài viết của chính mình");
            }

            if (reportRepository.existsByReporterIdAndPostIdAndState(reporterId, post.getId(), ReportState.PENDING)) {
                throw new ConflictException("Bạn đã gửi báo cáo cho bài viết này trước đó và đang chờ xử lý");
            }

        } else if (request.getTargetType() == ReportTargetType.COMMENT) {
            comment = comments.reportTarget(reporterId,request.getTargetId());

            if (comment.getAuthor().getId().equals(reporterId)) {
                throw new BadRequestException("Bạn không thể tự báo cáo bình luận của chính mình");
            }

            if (reportRepository.existsByReporterIdAndCommentIdAndState(reporterId, comment.getId(), ReportState.PENDING)) {
                throw new ConflictException("Bạn đã gửi báo cáo cho bình luận này trước đó và đang chờ xử lý");
            }
        } else {
            throw new BadRequestException("Loại đối tượng báo cáo không hợp lệ");
        }
        User reporter=users.findById(reporterId);

        String detail = request.getDetail() != null && !request.getDetail().isBlank()
                ? request.getDetail().trim()
                : null;

        Report report = new Report(
                reporter,
                request.getTargetType(),
                post,
                comment,
                request.getReason(),
                detail
        );

        Report saved = reportRepository.save(report);
        var response = ReportResponseDto.fromEntity(saved);
        boolean readable = post != null ? posts.canRead(reporterId, post.getId())
                : comments.canRead(reporterId, comment.getPost().getId(), comment.getId());
        // A block must not prevent reporting harassment, nor turn report creation into a read bypass.
        if (!readable) { response.setTargetSnippet(null); response.setTargetAuthorId(null); response.setTargetAuthorDisplayName(null); }
        return response;
    }

    @Transactional(readOnly = true)
    public Page<ReportResponseDto> getAdminReports(ReportState state, Pageable pageable) {
        return getAdminReports(state, null, null, null, pageable);
    }

    @Transactional(readOnly = true)
    public Page<ReportResponseDto> getAdminReports(
            ReportState state,
            ReportTargetType targetType,
            ReportReason reason,
            String q,
            Pageable pageable) {
        String pattern = null;
        if (q != null && !q.isBlank()) {
            String trimmed = q.strip();
            if (trimmed.length() > 120) {
                throw new BadRequestException("Từ khóa tìm kiếm báo cáo quá dài.");
            }
            String escaped = trimmed.toLowerCase(Locale.ROOT)
                    .replace("!", "!!")
                    .replace("%", "!%")
                    .replace("_", "!_");
            pattern = "%" + escaped + "%";
        }
        if (targetType == null && reason == null && pattern == null) {
            Page<Report> reports = state != null
                    ? reportRepository.findByStateOrderByCreatedAtDesc(state, pageable)
                    : reportRepository.findAllByOrderByCreatedAtDesc(pageable);
            return reports.map(ReportResponseDto::fromEntity);
        }
        return reportRepository.adminSearch(state, targetType, reason, pattern, pageable)
                .map(ReportResponseDto::fromEntity);
    }

    @Transactional(readOnly = true)
    public ReportStatisticsDto getReportStatistics() {
        Map<ReportState, Long> stateCounts = new EnumMap<>(ReportState.class);
        for (var row : reportRepository.countByStateGrouped()) {
            if (row.getState() != null) {
                stateCounts.put(row.getState(), row.getTotal());
            }
        }
        Map<ReportTargetType, Long> targetCounts = new EnumMap<>(ReportTargetType.class);
        for (var row : reportRepository.countByTargetTypeGrouped()) {
            if (row.getTargetType() != null) {
                targetCounts.put(row.getTargetType(), row.getTotal());
            }
        }
        long pending = stateCounts.getOrDefault(ReportState.PENDING, 0L);
        long reviewed = stateCounts.getOrDefault(ReportState.REVIEWED, 0L);
        long resolved = stateCounts.getOrDefault(ReportState.RESOLVED, 0L);
        long dismissed = stateCounts.getOrDefault(ReportState.DISMISSED, 0L);
        long total = pending + reviewed + resolved + dismissed;
        long postTotal = targetCounts.getOrDefault(ReportTargetType.POST, 0L);
        long commentTotal = targetCounts.getOrDefault(ReportTargetType.COMMENT, 0L);
        return new ReportStatisticsDto(
                total,
                pending,
                reviewed,
                resolved,
                dismissed,
                new ReportStatisticsDto.TargetDistribution(postTotal, commentTotal)
        );
    }
}
