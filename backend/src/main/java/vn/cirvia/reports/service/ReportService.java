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
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.service.UserService;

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
        Page<Report> reports;
        if (state != null) {
            reports = reportRepository.findByStateOrderByCreatedAtDesc(state, pageable);
        } else {
            reports = reportRepository.findAllByOrderByCreatedAtDesc(pageable);
        }
        return reports.map(ReportResponseDto::fromEntity);
    }
}
