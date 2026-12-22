package vn.cirvia.dashboard;

import com.fasterxml.jackson.annotation.JsonProperty;
import java.time.Instant;
import java.util.Map;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.appeals.AppealModels;
import vn.cirvia.appeals.service.AppealService;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.moderation.service.AdminModerationService;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.dto.ReportStatisticsDto;
import vn.cirvia.reports.service.ReportService;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class DashboardSummaryService {

    public record UserSummaryCounts(long total, long active, long suspended) {
    }

    public record ContentSummaryCounts(long total, long published, long hidden, long deleted) {
    }

    public record AppealSummaryCounts(
            boolean available,
            long total,
            @JsonProperty("SUBMITTED") long submitted,
            @JsonProperty("ACCEPTED") long accepted,
            @JsonProperty("REJECTED") long rejected) {
    }

    public record ModerationSummaryCounts(
            boolean available,
            boolean enabled,
            boolean observeOnly,
            int persistencePending,
            long totalRecords,
            long completed,
            long needsReview,
            long highPriority,
            long failed) {
    }

    public record DashboardSummaryDto(
            UserSummaryCounts users,
            ContentSummaryCounts posts,
            ContentSummaryCounts comments,
            ReportStatisticsDto reports,
            AppealSummaryCounts appeals,
            ModerationSummaryCounts moderation,
            Instant generatedAt) {
    }

    private final UserRepository userRepository;
    private final PostRepository postRepository;
    private final CommentRepository commentRepository;
    private final ReportService reportService;
    private final EnforcementService enforcementService;
    private final AppealService appealService;
    private final AdminModerationService moderationService;

    public DashboardSummaryService(
            UserRepository userRepository,
            PostRepository postRepository,
            CommentRepository commentRepository,
            ReportService reportService,
            EnforcementService enforcementService,
            AppealService appealService,
            AdminModerationService moderationService) {
        this.userRepository = userRepository;
        this.postRepository = postRepository;
        this.commentRepository = commentRepository;
        this.reportService = reportService;
        this.enforcementService = enforcementService;
        this.appealService = appealService;
        this.moderationService = moderationService;
    }

    @Transactional(readOnly = true)
    public DashboardSummaryDto summary() {
        long activeUsers = userRepository.countByStatus(UserStatus.ACTIVE);
        long suspendedUsers = userRepository.countByStatus(UserStatus.SUSPENDED);
        UserSummaryCounts users = new UserSummaryCounts(
                activeUsers + suspendedUsers,
                activeUsers,
                suspendedUsers
        );

        long pubPosts = postRepository.countByVisibility(PostVisibility.PUBLISHED);
        long hidPosts = postRepository.countByVisibility(PostVisibility.HIDDEN);
        long delPosts = postRepository.countByVisibility(PostVisibility.DELETED);
        ContentSummaryCounts posts = new ContentSummaryCounts(
                pubPosts + hidPosts + delPosts,
                pubPosts,
                hidPosts,
                delPosts
        );

        long pubComments = commentRepository.countByVisibility(PostVisibility.PUBLISHED);
        long hidComments = commentRepository.countByVisibility(PostVisibility.HIDDEN);
        long delComments = commentRepository.countByVisibility(PostVisibility.DELETED);
        ContentSummaryCounts comments = new ContentSummaryCounts(
                pubComments + hidComments + delComments,
                pubComments,
                hidComments,
                delComments
        );

        ReportStatisticsDto reports = reportService.getReportStatistics();

        AppealSummaryCounts appeals;
        if (enforcementService.ready()) {
            AppealModels.Statistics appStats = appealService.adminStatistics();
            appeals = new AppealSummaryCounts(
                    true,
                    appStats.total(),
                    appStats.submitted(),
                    appStats.accepted(),
                    appStats.rejected()
            );
        } else {
            appeals = new AppealSummaryCounts(false, 0, 0, 0, 0);
        }

        ModerationSummaryCounts moderation;
        var modStatus = moderationService.status();
        if ("READY".equals(modStatus.storageState())) {
            var modStats = moderationService.statistics(AdminModerationService.filter(Map.of("view", "current")));
            moderation = new ModerationSummaryCounts(
                    true,
                    modStatus.enabled(),
                    modStatus.observeOnly(),
                    modStatus.persistencePending(),
                    modStats.totalRecords(),
                    modStats.completed(),
                    modStats.needsReview(),
                    modStats.highPriority(),
                    modStats.failed()
            );
        } else {
            moderation = new ModerationSummaryCounts(
                    false,
                    modStatus.enabled(),
                    modStatus.observeOnly(),
                    modStatus.persistencePending(),
                    0, 0, 0, 0, 0
            );
        }

        return new DashboardSummaryDto(
                users,
                posts,
                comments,
                reports,
                appeals,
                moderation,
                Instant.now()
        );
    }
}
