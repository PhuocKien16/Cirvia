package vn.cirvia.appeals.service;
import java.time.Instant;
import java.util.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.appeals.AppealModels.*;
import vn.cirvia.appeals.repository.AppealRepository;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.policy.AppealPolicy;
import vn.cirvia.enforcement.policy.EnforcementPolicy.Action;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.common.exception.*;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.notifications.service.ContentNotificationWriter;

@Service public class AppealService {
    private final AppealRepository repository;private final EnforcementService enforcement;private final ContentNotificationWriter notices;
    private final AppealPolicy policy=new AppealPolicy();
    public AppealService(AppealRepository repository,EnforcementService enforcement,ContentNotificationWriter notices){this.repository=repository;this.enforcement=enforcement;this.notices=notices;}
    @Transactional public Dto submit(long owner,long decisionId,Submit command){
        enforcement.requireReady();var actor=enforcement.actor(owner);String key=EnforcementService.key(command.commandKey()),reason=EnforcementService.reason(command.reason()),hash=EnforcementService.hash("SUBMIT",decisionId,reason);
        var replay=repository.replay(owner,key);if(replay.isPresent()){if(!replay.get().fingerprint().equals(hash))throw new ConflictException("UUID đã được dùng cho khiếu nại khác.");return owner(owner,replay.get().appealId());}
        var original=enforcement.decision(decisionId);var row=enforcement.lockDecisionSource(decisionId);var own=enforcement.ownerDecision(owner,decisionId);
        if(!original.action().equals("HIDE"))throw new ConflictException("Chỉ khiếu nại quyết định HIDE.");
        var plan=policy.submit(actor,new AppealPolicy.RecordedDecision(decisionId,row.ownerId(),Action.HIDE,own.eligibleForAppeal()),reason,repository.byDecision(decisionId).isPresent());
        Instant now=Instant.now();var appeal=repository.insert(decisionId,owner,plan.reason(),now);var event=repository.addEvent(appeal,owner,key,hash,null,"SUBMITTED",reason,null,null,now);notices.appeal(owner,event.id(),"APPEAL_RECEIVED",now);return dto(appeal);
    }
    @Transactional @PreAuthorize("hasRole('ADMIN')") public AdminDto review(long admin,long id,Review command){
        enforcement.requireReady();var actor=enforcement.actor(admin);if(actor.role()!=UserRole.ADMIN)throw new ForbiddenException("Chỉ ADMIN được xử lý khiếu nại.");
        if(command.expectedRevision()==null||command.expectedRevision()<0||!Set.of("ACCEPTED","REJECTED").contains(Objects.toString(command.outcome(),"")))throw new BadRequestException("Kết quả khiếu nại không hợp lệ.");
        String key=EnforcementService.key(command.commandKey()),reason=EnforcementService.reason(command.reason()),note=command.privateNote()==null||command.privateNote().isBlank()?null:command.privateNote().strip();if(note!=null&&note.length()>1000)throw new BadRequestException("Ghi chú quá dài.");
        String hash=EnforcementService.hash("REVIEW",id,command.expectedRevision(),command.outcome(),reason,note);
        var replay=repository.replay(admin,key);if(replay.isPresent()){if(replay.get().appealId()!=id||!replay.get().fingerprint().equals(hash))throw new ConflictException("UUID đã được dùng cho yêu cầu khác.");return admin(id);}
        var initial=repository.find(id,false).orElseThrow(AppealService::missing);enforcement.lockDecisionSource(initial.decisionId());var row=repository.find(id,true).orElseThrow(AppealService::missing);
        var plan=policy.review(actor,new AppealPolicy.Appeal(id,row.decisionId(),row.ownerId(),AppealPolicy.Status.valueOf(row.status()),row.revision()),new AppealPolicy.ReviewCommand(AppealPolicy.Status.valueOf(command.outcome()),command.expectedRevision(),reason));
        if(!plan.changed())throw new ConflictException("Khiếu nại đã được xử lý.");
        Long restoration=null;if(command.outcome().equals("ACCEPTED"))restoration=enforcement.acceptRestore(admin,row.decisionId(),key,reason,note).decision().decision().id();
        Instant now=Instant.now();var event=repository.addEvent(row,admin,key,hash,row.status(),command.outcome(),reason,note,restoration,now);repository.reviewed(row,command.outcome(),now);notices.appeal(row.ownerId(),event.id(),command.outcome().equals("ACCEPTED")?"APPEAL_ACCEPTED":"APPEAL_REJECTED",now);return admin(id);
    }
    @Transactional(readOnly=true) public Dto owner(long viewer,long id){enforcement.requireReady();var row=repository.find(id,false).filter(a->a.ownerId()==viewer).orElseThrow(AppealService::missing);return dto(row);}
    @Transactional(readOnly=true) public Page<Dto> owned(long viewer,int page,int size){enforcement.requireReady();EnforcementService.paging(page,size);long total=repository.count(viewer,null);return new Page<>(repository.list(viewer,null,page,size).stream().map(this::dto).toList(),total,(total+size-1)/size,page,size);}
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public AdminDto admin(long id){enforcement.requireReady();var row=repository.find(id,false).orElseThrow(AppealService::missing);var events=repository.events(id);Long reviewer=events.stream().filter(e->e.before()!=null).map(Event::actorId).findFirst().orElse(null);return new AdminDto(dto(row),row.ownerId(),reviewer,events);}
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public Page<AdminDto> adminList(String status,int page,int size){enforcement.requireReady();EnforcementService.paging(page,size);if(status!=null&&status.isBlank())status=null;if(status!=null&&!Set.of("SUBMITTED","ACCEPTED","REJECTED").contains(status))throw new BadRequestException("Trạng thái khiếu nại không hợp lệ.");long total=repository.count(null,status);return new Page<>(repository.list(null,status,page,size).stream().map(a->admin(a.id())).toList(),total,(total+size-1)/size,page,size);}
    @Transactional(readOnly=true) public Dto forNotification(long viewer,long eventId){var event=repository.event(eventId).orElseThrow(AppealService::missing);return owner(viewer,event.appealId());}
    private Dto dto(Row row){var review=repository.events(row.id()).stream().filter(e->e.before()!=null).findFirst().orElse(null);return new Dto(row.id(),row.decisionId(),row.reason(),row.status(),row.revision(),review==null?null:review.reason(),row.createdAt(),review==null?null:review.createdAt(),enforcement.ownerDecision(row.ownerId(),row.decisionId()));}
    public static ResourceNotFoundException missing(){return new ResourceNotFoundException("Không tìm thấy khiếu nại.");}
}
