package vn.cirvia.enforcement;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.Instant;
import java.util.List;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.enforcement.policy.EnforcementPolicy.*;
import vn.cirvia.posts.entity.PostVisibility;

public final class EnforcementModels {
    private EnforcementModels() {}
    public record Source(TargetType type,long id,long postId,long ownerId,String text,State current,State parentPost,State parentComment,List<String> images) {}
    public record Command(@NotBlank @Pattern(regexp="[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}") String commandKey,
            @NotBlank @Pattern(regexp="HIDE|RESTORE|REQUEST_DELETE|CANCEL_DELETE|SOFT_DELETE") String action,
            @NotNull @Min(0) Long expectedRevision,@NotBlank @Size(max=1000) String reason,@Size(max=1000) String privateNote,Long sourceReportId,String confirmation) {
        @JsonAnySetter public void unknown(String key,Object ignored){throw new BadRequestException("Yêu cầu xử lý chứa trường không được hỗ trợ.");}
        @Override public String toString(){return "EnforcementCommand[reason redacted]";}
    }
    public record CaseRow(long id,TargetType type,long targetId,long ownerId,long revision,Long activeHideId,String deletionState,Instant deletionRequestedAt,Instant deletionEligibleAt) {}
    public record CaseDto(Long caseId,String targetType,long targetId,long postId,String ownVisibility,String effectiveVisibility,long revision,Long activeHideDecisionId,String deletionState,Instant deletionEligibleAt) {}
    public record Decision(long id,long caseId,long caseRevision,long actorId,String commandKey,String commandFingerprint,String action,String visibilityBefore,String visibilityAfter,String reason,String privateNote,Long sourceReportId,Long relatedHideDecisionId,Instant createdAt) {}
    public record AdminDecision(Decision decision,String targetType,long targetId,long postId,long ownerId) {}
    public record OwnerDecision(long id,String targetType,long targetId,long postId,String action,String reason,Instant createdAt,String currentOwnVisibility,String currentEffectiveVisibility,String ownText,List<String> imageUrls,boolean contentAvailable,boolean eligibleForAppeal,Long appealId,String appealStatus,String deletionState,Instant deletionEligibleAt) {}
    public record Receipt(boolean replayed,AdminDecision decision,CaseDto current) {}
    public record Page<T>(List<T> content,long totalElements,long totalPages,int number,int size) {}
    public static boolean deleted(Source source){return source.current().deleted()||source.current().visibility()==PostVisibility.DELETED;}
    public static String effective(Source source){if(deleted(source))return "DELETED";if(!source.current().published()||source.parentPost()!=null&&!source.parentPost().published()||source.parentComment()!=null&&!source.parentComment().published())return "HIDDEN";return "PUBLISHED";}
}
