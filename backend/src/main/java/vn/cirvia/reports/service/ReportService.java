package vn.cirvia.reports.service;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ConflictException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.dto.CreateReportRequest;
import vn.cirvia.reports.dto.ReportResponseDto;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;

@Service
public class ReportService {

    private final ReportRepository reportRepository;
    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final UserRepository userRepository;

    public ReportService(ReportRepository reportRepository,
                         PostRepository postRepository,
                         CommentRepository commentRepository,
                         UserRepository userRepository) {
        this.reportRepository = reportRepository;
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.userRepository = userRepository;
    }

    @Transactional
    public ReportResponseDto createReport(Long reporterId, CreateReportRequest request) {
        User reporter = userRepository.findById(reporterId)
                .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));

        Post post = null;
        Comment comment = null;

        if (request.getTargetType() == ReportTargetType.POST) {
            post = postRepository.findById(request.getTargetId())
                    .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));

            if (post.getVisibility() == PostVisibility.DELETED) {
                throw new ResourceNotFoundException("Bài viết không tồn tại hoặc đã bị xóa");
            }

            if (post.getAuthor().getId().equals(reporterId)) {
                throw new BadRequestException("Bạn không thể tự báo cáo bài viết của chính mình");
            }

            if (reportRepository.existsByReporterIdAndPostIdAndState(reporterId, post.getId(), ReportState.PENDING)) {
                throw new ConflictException("Bạn đã gửi báo cáo cho bài viết này trước đó và đang chờ xử lý");
            }

        } else if (request.getTargetType() == ReportTargetType.COMMENT) {
            comment = commentRepository.findById(request.getTargetId())
                    .orElseThrow(() -> new ResourceNotFoundException("Bình luận không tồn tại"));

            if (comment.getVisibility() == PostVisibility.DELETED) {
                throw new ResourceNotFoundException("Bình luận không tồn tại hoặc đã bị xóa");
            }

            if (comment.getAuthor().getId().equals(reporterId)) {
                throw new BadRequestException("Bạn không thể tự báo cáo bình luận của chính mình");
            }

            if (reportRepository.existsByReporterIdAndCommentIdAndState(reporterId, comment.getId(), ReportState.PENDING)) {
                throw new ConflictException("Bạn đã gửi báo cáo cho bình luận này trước đó và đang chờ xử lý");
            }
        } else {
            throw new BadRequestException("Loại đối tượng báo cáo không hợp lệ");
        }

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
        return ReportResponseDto.fromEntity(saved);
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
