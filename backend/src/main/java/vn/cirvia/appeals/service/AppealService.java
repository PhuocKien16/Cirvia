package vn.cirvia.appeals.service;
import java.time.Instant;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.appeals.AppealModels.*;
import vn.cirvia.appeals.repository.AppealRepository;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.policy.AppealPolicy;
import vn.cirvia.enforcement.policy.EnforcementPolicy.Action;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.common.exception.*;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.notifications.service.ContentNotificationWriter;

@Service public class AppealService {
    private final AppealRepository repository;private final EnforcementService enforcement;private final ContentNotificationWriter notices;
    private final UserRepository users;private final AdminAuditService audit;
    private final AppealPolicy policy=new AppealPolicy();
    public AppealService(AppealRepository repository,EnforcementService enforcement,ContentNotificationWriter notices){
        this(repository,enforcement,notices,null,null);
    }
    @Autowired
    public AppealService(AppealRepository repository,EnforcementService enforcement,ContentNotificationWriter notices,UserRepository users,AdminAuditService audit){this.repository=repository;this.enforcement=enforcement;this.notices=notices;this.users=users;this.audit=audit;}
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
        Instant now=Instant.now();var event=repository.addEvent(row,admin,key,hash,row.status(),command.outcome(),reason,note,restoration,now);repository.reviewed(row,command.outcome(),now);
        if(audit!=null){
            audit.record(new AuditRecordCommand(admin,command.outcome().equals("ACCEPTED")?"APPEAL_ACCEPT":"APPEAL_REJECT","APPEAL",row.id(),row.status(),command.outcome(),reason,"APPEAL_EVENT",event.id(),key,now));
        }
        notices.appeal(row.ownerId(),event.id(),command.outcome().equals("ACCEPTED")?"APPEAL_ACCEPTED":"APPEAL_REJECTED",now);return admin(id);
    }
    @Transactional(readOnly=true) public Dto owner(long viewer,long id){enforcement.requireReady();var row=repository.find(id,false).filter(a->a.ownerId()==viewer).orElseThrow(AppealService::missing);return dto(row);}
    @Transactional(readOnly=true) public Page<Dto> owned(long viewer,int page,int size){enforcement.requireReady();EnforcementService.paging(page,size);long total=repository.count(viewer,null);return new Page<>(repository.list(viewer,null,page,size).stream().map(this::dto).toList(),total,(total+size-1)/size,page,size);}
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public AdminDto admin(long id){
        enforcement.requireReady();
        var row=repository.find(id,false).orElseThrow(AppealService::missing);
        return enrichAdminRows(List.of(row)).get(0);
    }
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public Page<AdminDto> adminList(String status,int page,int size){
        return adminList(status,null,null,page,size);
    }
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public Page<AdminDto> adminList(String status,String targetType,String q,int page,int size){
        enforcement.requireReady();EnforcementService.paging(page,size);
        if(status!=null&&status.isBlank())status=null;
        if(status!=null&&!Set.of("SUBMITTED","ACCEPTED","REJECTED").contains(status))throw new BadRequestException("Trạng thái khiếu nại không hợp lệ.");
        if(targetType!=null&&targetType.isBlank())targetType=null;
        if(targetType!=null&&!Set.of("POST","COMMENT").contains(targetType))throw new BadRequestException("Loại nội dung khiếu nại không hợp lệ.");
        String pattern=null;
        if(q!=null&&!q.isBlank()){
            String trimmed=q.strip();
            if(trimmed.length()>120)throw new BadRequestException("Từ khóa tìm kiếm khiếu nại quá dài.");
            pattern="%"+trimmed.toLowerCase(Locale.ROOT).replace("!", "!!").replace("%", "!%").replace("_", "!_")+"%";
        }
        long total=(targetType==null&&pattern==null)?repository.count(null,status):repository.adminCount(status,targetType,pattern);
        List<Row> rows=(targetType==null&&pattern==null)?repository.list(null,status,page,size):repository.adminList(status,targetType,pattern,page,size);
        return new Page<>(enrichAdminRows(rows),total,(total+size-1)/size,page,size);
    }
    @Transactional(readOnly=true) @PreAuthorize("hasRole('ADMIN')") public Statistics adminStatistics(){
        enforcement.requireReady();
        var map=repository.statusCounts();
        long sub=map.getOrDefault("SUBMITTED",0L),acc=map.getOrDefault("ACCEPTED",0L),rej=map.getOrDefault("REJECTED",0L);
        return new Statistics(sub+acc+rej,sub,acc,rej);
    }
    private List<AdminDto> enrichAdminRows(List<Row> rows){
        if(rows.isEmpty())return List.of();
        Map<Long,List<Event>> eventsByAppeal=new HashMap<>();
        Set<Long> userIds=new HashSet<>();
        for(Row row:rows){
            userIds.add(row.ownerId());
            List<Event> evs=repository.events(row.id());
            eventsByAppeal.put(row.id(),evs);
            for(Event ev:evs)userIds.add(ev.actorId());
        }
        Map<Long,UserSummary> userMap=new HashMap<>();
        if(users!=null&&!userIds.isEmpty()){
            for(User u:users.findAllById(userIds)){
                userMap.put(u.getId(),new UserSummary(u.getId(),u.getDisplayName(),u.getEmail(),u.getAvatarId()));
            }
        }
        List<AdminDto> result=new ArrayList<>(rows.size());
        for(Row row:rows){
            List<Event> evs=eventsByAppeal.getOrDefault(row.id(),List.of());
            Long reviewerId=evs.stream().filter(e->e.before()!=null).map(Event::actorId).findFirst().orElse(null);
            Map<Long,UserSummary> actors=new HashMap<>();
            if(userMap.containsKey(row.ownerId()))actors.put(row.ownerId(),userMap.get(row.ownerId()));
            for(Event ev:evs){
                if(userMap.containsKey(ev.actorId()))actors.put(ev.actorId(),userMap.get(ev.actorId()));
            }
            result.add(new AdminDto(dto(row),row.ownerId(),reviewerId,evs,userMap.get(row.ownerId()),reviewerId==null?null:userMap.get(reviewerId),actors));
        }
        return result;
    }
    @Transactional(readOnly=true) public Dto forNotification(long viewer,long eventId){var event=repository.event(eventId).orElseThrow(AppealService::missing);return owner(viewer,event.appealId());}
    private Dto dto(Row row){var review=repository.events(row.id()).stream().filter(e->e.before()!=null).findFirst().orElse(null);return new Dto(row.id(),row.decisionId(),row.reason(),row.status(),row.revision(),review==null?null:review.reason(),row.createdAt(),review==null?null:review.createdAt(),enforcement.ownerDecision(row.ownerId(),row.decisionId()));}
    public static ResourceNotFoundException missing(){return new ResourceNotFoundException("Không tìm thấy khiếu nại.");}
}
