package vn.cirvia.enforcement.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.common.exception.*;
import vn.cirvia.enforcement.EnforcementModels;
import vn.cirvia.enforcement.EnforcementModels.*;
import vn.cirvia.enforcement.EnforcementModels.Command;
import vn.cirvia.enforcement.policy.EnforcementPolicy;
import vn.cirvia.enforcement.policy.EnforcementPolicy.*;
import vn.cirvia.enforcement.repository.EnforcementRepository;
import vn.cirvia.appeals.service.AppealStatusService;
import vn.cirvia.comments.service.CommentEnforcementSourceService;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.service.PostEnforcementSourceService;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.service.UserLockService;
import vn.cirvia.reports.service.ReportEnforcementContextService;
import vn.cirvia.notifications.service.ContentNotificationWriter;

@Service public class EnforcementService {
    public static final class NotReady extends RuntimeException {public NotReady(){super("Workflow kiểm duyệt chưa có schema đã được duyệt hoặc database chưa sẵn sàng.");}}
    private final EnforcementRepository repository;private final PostEnforcementSourceService posts;private final CommentEnforcementSourceService comments;
    private final UserLockService users;private final ContentNotificationWriter notices;private final AppealStatusService appeals;private final ReportEnforcementContextService reports;
    private final AdminAuditService audit;
    private final EnforcementPolicy policy=new EnforcementPolicy();
    public EnforcementService(EnforcementRepository repository,PostEnforcementSourceService posts,CommentEnforcementSourceService comments,UserLockService users,ContentNotificationWriter notices,AppealStatusService appeals,ReportEnforcementContextService reports){
        this(repository,posts,comments,users,notices,appeals,reports,null);
    }
    @Autowired
    public EnforcementService(EnforcementRepository repository,PostEnforcementSourceService posts,CommentEnforcementSourceService comments,UserLockService users,ContentNotificationWriter notices,AppealStatusService appeals,ReportEnforcementContextService reports,AdminAuditService audit){this.repository=repository;this.posts=posts;this.comments=comments;this.users=users;this.notices=notices;this.appeals=appeals;this.reports=reports;this.audit=audit;}
    public boolean ready(){return repository.ready();}
    public void requireReady(){if(!ready())throw new NotReady();}
    public static long id(String raw){try{long id=Long.parseLong(raw);if(id<1)throw new NumberFormatException();return id;}catch(NumberFormatException failure){throw new BadRequestException("Mã nội dung không hợp lệ.");}}
    public static void paging(int page,int size){if(page<0||page>1_000_000||size<1||size>50)throw new BadRequestException("Phân trang không hợp lệ.");}
    public static String reason(String value){if(value==null||value.strip().isEmpty()||value.strip().length()>1000)throw new BadRequestException("Lý do phải từ 1 đến 1000 đơn vị UTF-16.");return value.strip();}
    public static String key(String raw){if(raw==null||!raw.matches("[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}"))throw new BadRequestException("commandKey phải là UUID hợp lệ.");return UUID.fromString(raw).toString();}
    public static String hash(Object... values){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(new ObjectMapper().writeValueAsString(Arrays.asList(values)).getBytes(StandardCharsets.UTF_8)));}catch(Exception failure){throw new IllegalStateException("COMMAND_FINGERPRINT_FAILED");}}
    public Source source(TargetType type,long target,boolean lock){return lock?(type==TargetType.POST?posts.lock(target):comments.lock(target)):(type==TargetType.POST?posts.read(target):comments.read(target)).orElseThrow(PostEnforcementSourceService::missing);}
    public Actor actor(long id){var user=users.lockUser(id,true);return new Actor(id,user.getRole(),user.getStatus());}
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public CaseDto current(TargetType type,long target,Long postId){requireReady();var source=source(type,target,false);matchesPost(source,postId);return projection(source,repository.find(type,target,false).orElse(null));}
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public Page<AdminDecision> history(TargetType type,long target,Long postId,int page,int size){requireReady();paging(page,size);var source=source(type,target,false);matchesPost(source,postId);var row=repository.find(type,target,false).orElse(null);if(row==null)return new Page<>(List.of(),0,0,page,size);long total=repository.historyCount(row.id());return new Page<>(repository.history(row.id(),page,size).stream().map(d->admin(d,row,source)).toList(),total,(total+size-1)/size,page,size);}
    @Transactional @PreAuthorize("hasRole('ADMIN')") public Receipt enforce(long actor,TargetType type,long target,Long postId,Command command){return perform(actor,type,target,postId,command,false,null);}
    @Transactional(propagation=Propagation.MANDATORY) public Receipt acceptRestore(long actor,long hideDecision,String commandKey,String reason,String privateNote){
        if(actor(actor).role()!=UserRole.ADMIN)throw new ForbiddenException("Chỉ ADMIN được chấp nhận khiếu nại.");
        var original=decision(hideDecision);var row=caseFor(original);var source=source(row.type(),row.targetId(),true);row=repository.byId(row.id(),true).orElseThrow();
        return perform(actor,row.type(),row.targetId(),source.postId(),new Command(commandKey,"RESTORE",row.revision(),reason,privateNote,null,null),true,hideDecision);
    }
    private Receipt perform(long actorId,TargetType type,long target,Long postId,Command command,boolean accepting,Long requiredHide){
        requireReady();var actor=actor(actorId);if(actor.role()!=UserRole.ADMIN)throw new ForbiddenException("Chỉ ADMIN được xử lý nội dung.");
        if(command==null||command.expectedRevision()==null||command.expectedRevision()<0||!Set.of("HIDE","RESTORE","REQUEST_DELETE","CANCEL_DELETE","SOFT_DELETE").contains(Objects.toString(command.action(),"")))throw new BadRequestException("Yêu cầu xử lý không hợp lệ.");
        String key=key(command.commandKey()),reason=reason(command.reason()),note=command.privateNote()==null||command.privateNote().isBlank()?null:command.privateNote().strip();if(note!=null&&note.length()>1000)throw new BadRequestException("Ghi chú quá dài.");
        String fingerprint=hash(type.name(),target,command.action(),command.expectedRevision(),reason,note,command.sourceReportId(),command.confirmation());
        var replay=repository.replay(actorId,key);if(replay.isPresent()){var d=replay.get();var row=caseFor(d);if(row.type()!=type||row.targetId()!=target||!d.commandFingerprint().equals(fingerprint))throw new ConflictException("UUID đã được dùng cho yêu cầu khác.");var source=source(type,target,false);matchesPost(source,postId);return new Receipt(true,admin(d,row,source),projection(source,row));}
        var source=source(type,target,true);matchesPost(source,postId);var row=repository.find(type,target,true).orElse(null);long revision=row==null?0:row.revision();Long active=row==null?null:row.activeHideId();
        if(command.expectedRevision()!=revision)throw new ConflictException("Nội dung xử lý đã thay đổi. Hãy tải lại.");
        if(requiredHide!=null&&!Objects.equals(requiredHide,active))throw new ConflictException("Quyết định ẩn đã được thay thế.");
        if(EnforcementModels.deleted(source))throw new ConflictException("Nội dung đã xóa không thể khôi phục hoặc xử lý lại.");
        reports.requireTarget(command.sourceReportId(),type.name(),target);
        String action=command.action(),before=source.current().visibility().name(),after=before,deletion=row==null?"NONE":row.deletionState();Instant now=Instant.now(),requested=row==null?null:row.deletionRequestedAt(),eligible=row==null?null:row.deletionEligibleAt();Long related=null;
        if(action.equals("HIDE")||action.equals("RESTORE")) {
            if(action.equals("RESTORE")&&!accepting&&appeals.pending(active))throw new ConflictException("Hãy xử lý ACCEPT khiếu nại đang chờ để khôi phục nhất quán.");
            var plan=policy.transition(actor,new Target(type,target,source.current(),source.parentPost(),source.parentComment(),revision,active),new EnforcementPolicy.Command(Action.valueOf(action),revision,reason));
            if(!plan.changed())throw new ConflictException("Nội dung đã ở trạng thái này.");after=plan.after().name();related=plan.resolvesDecisionId();
            if(action.equals("RESTORE")){deletion="NONE";requested=null;eligible=null;}
        } else {
            if(row==null||active==null||!before.equals("HIDDEN"))throw new ConflictException("Chỉ xử lý xóa khi có quyết định HIDE hiện tại.");related=active;
            if(action.equals("REQUEST_DELETE")){if(!deletion.equals("NONE"))throw new ConflictException("Đã có yêu cầu chờ xóa.");deletion="REQUESTED";requested=now;eligible=now.plus(Duration.ofDays(30));}
            else if(action.equals("CANCEL_DELETE")){if(!deletion.equals("REQUESTED"))throw new ConflictException("Không có yêu cầu chờ xóa.");deletion="NONE";requested=null;eligible=null;}
            else {if(!"SOFT_DELETE".equals(command.confirmation()))throw new BadRequestException("Cần xác nhận bổ sung SOFT_DELETE.");if(!deletion.equals("REQUESTED")||eligible==null||now.isBefore(eligible)||appeals.pending(active))throw new ConflictException("Chưa đủ 30 ngày hoặc còn khiếu nại đang chờ.");deletion="SOFT_DELETED";after="DELETED";}
        }
        if(row==null)row=repository.create(type,target,source.ownerId(),now);
        var decision=repository.insert(row,actorId,key,fingerprint,action,before,after,reason,note,command.sourceReportId(),related,now);
        Long nextActive=active;
        if(action.equals("HIDE"))nextActive=decision.id();
        else if(action.equals("RESTORE")||action.equals("SOFT_DELETE"))nextActive=null;
        if(!after.equals(before)){if(type==TargetType.POST)posts.visibility(target,PostVisibility.valueOf(after),now);else comments.visibility(target,PostVisibility.valueOf(after),now);}
        repository.update(row,nextActive,deletion,requested,eligible,now);
        if(audit!=null){
            String auditAction=switch(action){
                case "HIDE"->"CONTENT_HIDE";
                case "RESTORE"->"CONTENT_RESTORE";
                case "REQUEST_DELETE"->"CONTENT_DELETE_REQUEST";
                case "CANCEL_DELETE"->"CONTENT_DELETE_CANCEL";
                default->"CONTENT_SOFT_DELETE";
            };
            String prevAudit=action.equals("REQUEST_DELETE")||action.equals("CANCEL_DELETE")?(action.equals("REQUEST_DELETE")?"NONE":"REQUESTED"):before;
            String nextAudit=action.equals("REQUEST_DELETE")||action.equals("CANCEL_DELETE")?deletion:after;
            audit.record(new AuditRecordCommand(actorId,auditAction,type.name(),target,prevAudit,nextAudit,reason,"ENFORCEMENT_DECISION",decision.id(),key,now));
        }
        if(!accepting){String notice=switch(action){case "HIDE"->"CONTENT_HIDDEN";case "RESTORE"->"CONTENT_RESTORED";case "REQUEST_DELETE"->"DELETE_REQUESTED";case "CANCEL_DELETE"->"DELETE_CANCELLED";default->"CONTENT_SOFT_DELETED";};notices.decision(source.ownerId(),decision.id(),notice,now);}
        var updated=repository.byId(row.id(),false).orElseThrow();return new Receipt(false,admin(decision,updated,source),projection(source(type,target,false),updated));
    }
    public Decision decision(long id){requireReady();return repository.decision(id).orElseThrow(PostEnforcementSourceService::missing);}
    public CaseRow caseFor(Decision decision){return repository.byId(decision.caseId(),false).orElseThrow(PostEnforcementSourceService::missing);}
    @Transactional(propagation=Propagation.MANDATORY) public CaseRow lockDecisionSource(long decisionId){var row=caseFor(decision(decisionId));source(row.type(),row.targetId(),true);return repository.byId(row.id(),true).orElseThrow();}
    @Transactional(readOnly=true) public OwnerDecision ownerDecision(long viewer,long id){var d=decision(id);var row=caseFor(d);if(row.ownerId()!=viewer)throw PostEnforcementSourceService.missing();var source=source(row.type(),row.targetId(),false);if(source.ownerId()!=viewer)throw PostEnforcementSourceService.missing();return owner(d,row,source);}
    @Transactional(readOnly=true) public Page<OwnerDecision> ownerDecisions(long viewer,int page,int size){requireReady();paging(page,size);long total=repository.ownerCount(viewer);var rows=repository.ownerList(viewer,page,size).stream().map(d->owner(d,caseFor(d),source(caseFor(d).type(),caseFor(d).targetId(),false))).toList();return new Page<>(rows,total,(total+size-1)/size,page,size);}
    private OwnerDecision owner(Decision d,CaseRow row,Source source){var appeal=appeals.forDecision(d.id()).orElse(null);boolean available=!EnforcementModels.deleted(source);boolean eligible=d.action().equals("HIDE")&&Objects.equals(row.activeHideId(),d.id())&&source.current().visibility()==PostVisibility.HIDDEN&&appeal==null;return new OwnerDecision(d.id(),row.type().name(),row.targetId(),source.postId(),d.action(),d.reason(),d.createdAt(),source.current().visibility().name(),EnforcementModels.effective(source),available?source.text():null,available?source.images():List.of(),available,eligible,appeal==null?null:appeal.id(),appeal==null?null:appeal.status(),row.deletionState(),row.deletionEligibleAt());}
    private static AdminDecision admin(Decision d,CaseRow row,Source source){return new AdminDecision(d,row.type().name(),row.targetId(),source.postId(),source.ownerId());}
    private static CaseDto projection(Source source,CaseRow row){return new CaseDto(row==null?null:row.id(),source.type().name(),source.id(),source.postId(),source.current().visibility().name(),EnforcementModels.effective(source),row==null?0:row.revision(),row==null?null:row.activeHideId(),row==null?"NONE":row.deletionState(),row==null?null:row.deletionEligibleAt());}
    private static void matchesPost(Source source,Long expected){if(expected!=null&&source.postId()!=expected)throw PostEnforcementSourceService.missing();}
}
