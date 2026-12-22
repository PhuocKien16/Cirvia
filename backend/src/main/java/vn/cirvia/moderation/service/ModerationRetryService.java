package vn.cirvia.moderation.service;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.*;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.common.exception.*;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.service.UserLockService;
import vn.cirvia.moderation.*;
import vn.cirvia.moderation.config.ModerationProperties;
import vn.cirvia.moderation.repository.*;

@Service
@PreAuthorize("hasRole('ADMIN')")
public class ModerationRetryService {
    public record Request(@NotBlank @Pattern(regexp="[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}") String clientRequestId,
            @NotNull @Min(0) @Max(2147483645) Integer expectedAttemptCount,
            @NotBlank @Pattern(regexp="RETRY_FAILURE|REVIEW_AGAIN") String reasonCode) {
        @JsonAnySetter public void unknown(String key,Object ignored){throw new BadRequestException("Trường yêu cầu phân tích lại không hợp lệ.");}
    }
    public record Receipt(ModerationRequestRepository.Audit audit,String jobStatus,boolean alreadyRequested) {}
    public record AuditPage(List<ModerationRequestRepository.Audit> content,long totalElements,long totalPages,int number,int size) {}
    public static class RetryFailure extends RuntimeException {
        private final String code;private final int status;
        public RetryFailure(String code,int status){super("Chưa thể yêu cầu phân tích lại. Hãy tải công việc mới nhất và kiểm tra điều kiện.");this.code=code;this.status=status;}
        public String code(){return code;}public int status(){return status;}
    }
    private final ModerationHistoryRepository history;private final ModerationRequestRepository requests;private final DurableModerationService pipeline;
    private final UserLockService users;private final ModerationProperties properties;private final ModerationPolicy policy;
    private final AdminAuditService auditService;
    public ModerationRetryService(ModerationHistoryRepository history,ModerationRequestRepository requests,DurableModerationService pipeline,
            UserLockService users,ModerationProperties properties,ModerationPolicy policy){
        this(history,requests,pipeline,users,properties,policy,null);
    }
    @Autowired
    public ModerationRetryService(ModerationHistoryRepository history,ModerationRequestRepository requests,DurableModerationService pipeline,
            UserLockService users,ModerationProperties properties,ModerationPolicy policy,AdminAuditService auditService){
        this.history=history;this.requests=requests;this.pipeline=pipeline;this.users=users;this.properties=properties;this.policy=policy;this.auditService=auditService;
    }
    private void ready(){if(!"READY".equals(history.readiness())||!requests.available())throw new RetryFailure("REANALYSIS_AUDIT_UNAVAILABLE",503);}
    @Transactional
    public Receipt retry(String value,Long actor,Request request) {
        ready();long id=id(value);
        if(actor==null)throw new ForbiddenException("Cần phiên quản trị hợp lệ.");
        if(users.lockUser(actor,true).getRole()!=UserRole.ADMIN)throw new ForbiddenException("Cần quyền quản trị hiện tại.");
        if(request==null||request.expectedAttemptCount()==null||request.expectedAttemptCount()<0||request.expectedAttemptCount()>2147483645
                ||request.clientRequestId()==null||!request.clientRequestId().matches("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
                ||!Set.of("RETRY_FAILURE","REVIEW_AGAIN").contains(Objects.toString(request.reasonCode(),"")))throw new BadRequestException("Yêu cầu phân tích lại không hợp lệ.");
        String uuid=UUID.fromString(request.clientRequestId()).toString();
        var old=requests.replay(actor,uuid);
        if(old.isPresent()) {
            var audit=old.get();
            if(audit.jobId()!=id||audit.attemptBaseline()!=request.expectedAttemptCount()||!audit.reasonCode().equals(request.reasonCode()))throw new RetryFailure("REANALYSIS_REQUEST_CONFLICT",409);
            String state=history.lock(id).orElseThrow(()->new ResourceNotFoundException("Không tìm thấy công việc AI.")).status();
            return new Receipt(audit,state,true);
        }
        Instant now=Instant.now();
        if(requests.recentByActor(actor,now.minusSeconds(3600))>=3)throw new RetryFailure("REANALYSIS_RATE_LIMITED",429);
        var job=history.lock(id).orElseThrow(()->new ResourceNotFoundException("Không tìm thấy công việc AI."));
        if(!Set.of("COMPLETED","FAILED").contains(job.status())||pipeline.persistencePending(id))throw new RetryFailure("REANALYSIS_JOB_BUSY_OR_STALE",409);
        if(job.attempt()!=request.expectedAttemptCount())throw new RetryFailure("REANALYSIS_ATTEMPT_CHANGED",409);
        if(request.reasonCode().equals("RETRY_FAILURE")&&!job.status().equals("FAILED"))throw new RetryFailure("REANALYSIS_REASON_MISMATCH",409);
        if(requests.latest(id).map(a->a.requestedAt().isAfter(now.minusSeconds(30))).orElse(false))throw new RetryFailure("REANALYSIS_COOLDOWN",429);
        var source=pipeline.source(job.type(),job.targetId());
        if(source.isEmpty()||!source.get().available()||source.get().text()==null||!ModerationEngine.fingerprint(source.get().text()).equals(job.fingerprint())
                ||!job.model().equals(properties.model())||!job.ruleVersion().equals(policy.identity())||!job.redactionVersion().equals(TextRedactor.VERSION))throw new RetryFailure("REANALYSIS_SOURCE_CHANGED",409);
        if(!properties.enabled()||properties.apiKey()==null||properties.apiKey().isBlank())throw new RetryFailure("REANALYSIS_PROVIDER_NOT_CONFIGURED",503);
        var analysis=history.latest(id).orElse(null);
        String previousJobStatus=job.status();
        var audit=requests.insert(actor,uuid,id,analysis==null?null:analysis.id(),job.fingerprint(),request.reasonCode(),job.attempt(),now);
        history.requeue(id,now);
        if(auditService!=null){
            auditService.record(new AuditRecordCommand(actor,"MODERATION_REANALYZE","MODERATION_JOB",id,previousJobStatus,"QUEUED",request.reasonCode(),"MODERATION_REQUEST",audit.id(),uuid,now));
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization(){@Override public void afterCommit(){pipeline.submit(id);}});
        return new Receipt(audit,"QUEUED",false);
    }
    @Transactional(readOnly=true)
    public AuditPage list(String value,int page,int size){
        ready();long job=id(value);if(page<0||page>1_000_000||size<1||size>50)throw new BadRequestException("Phân trang audit không hợp lệ.");
        long total=requests.count(job);return new AuditPage(requests.list(job,page,size),total,(total+size-1)/size,page,size);
    }
    private static long id(String value){try{long id=Long.parseLong(value);if(id<1)throw new NumberFormatException();return id;}catch(NumberFormatException failure){throw new BadRequestException("Mã công việc AI không hợp lệ.");}}
}
