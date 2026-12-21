package vn.cirvia.appeals;
import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.Instant;
import java.util.List;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.enforcement.EnforcementModels.OwnerDecision;
public final class AppealModels {
    private AppealModels(){}
    public record Submit(@NotBlank @Pattern(regexp="[0-9a-fA-F-]{36}") String commandKey,@NotBlank @Size(max=1000) String reason){@JsonAnySetter public void unknown(String key,Object value){throw new BadRequestException("Trường khiếu nại không hợp lệ.");}}
    public record Review(@NotBlank @Pattern(regexp="[0-9a-fA-F-]{36}") String commandKey,@NotNull @Min(0) Long expectedRevision,@NotBlank @Pattern(regexp="ACCEPTED|REJECTED") String outcome,@NotBlank @Size(max=1000) String reason,@Size(max=1000) String privateNote){@JsonAnySetter public void unknown(String key,Object value){throw new BadRequestException("Trường xử lý khiếu nại không hợp lệ.");}}
    public record Row(long id,long decisionId,long ownerId,String reason,String status,long revision,Instant createdAt,Instant updatedAt){}
    public record Event(long id,long appealId,long revision,long actorId,String commandKey,String fingerprint,String before,String after,String reason,String privateNote,Long restorationDecisionId,Instant createdAt){}
    public record Dto(long id,long decisionId,String reason,String status,long revision,String reviewReason,Instant createdAt,Instant reviewedAt,OwnerDecision decision){}
    public record AdminDto(Dto appeal,long ownerId,Long reviewerId,List<Event> events){}
}
