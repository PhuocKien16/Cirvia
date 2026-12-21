package vn.cirvia.notifications.service;
import java.time.Instant;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.notifications.repository.ContentNotificationRepository;
import vn.cirvia.enforcement.EnforcementModels.*;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.appeals.service.AppealService;
import vn.cirvia.common.exception.ResourceNotFoundException;

@Service public class ContentNotificationService {
    public record Dto(long id,String type,String targetType,long targetId,long decisionId,Long appealId,String message,Instant createdAt,Instant readAt){}
    private final ContentNotificationRepository repository;private final EnforcementService enforcement;private final AppealService appeals;
    public ContentNotificationService(ContentNotificationRepository repository,EnforcementService enforcement,AppealService appeals){this.repository=repository;this.enforcement=enforcement;this.appeals=appeals;}
    @Transactional(readOnly=true) public boolean availableForPush(long viewer,long id,boolean unread){var row=repository.find(id).filter(n->n.recipientId()==viewer&&(!unread||n.readAt()==null));if(row.isEmpty())return false;dto(viewer,row.get());return true;}
    @Transactional(readOnly=true) public Page<Dto> inbox(long viewer,int page,int size){enforcement.requireReady();EnforcementService.paging(page,size);long total=repository.count(viewer,false);return new Page<>(repository.list(viewer,page,size).stream().map(row->dto(viewer,row)).toList(),total,(total+size-1)/size,page,size);}
    @Transactional(readOnly=true) public long unread(long viewer){enforcement.requireReady();return repository.count(viewer,true);}
    @Transactional public void mark(long viewer,long id){enforcement.requireReady();if(!repository.mark(viewer,id,Instant.now()))throw new ResourceNotFoundException("Không tìm thấy thông báo.");}
    @Transactional(readOnly=true) public Dto get(long viewer,long id){enforcement.requireReady();var row=repository.find(id).filter(r->r.recipientId()==viewer).orElseThrow(()->new ResourceNotFoundException("Không tìm thấy thông báo."));return dto(viewer,row);}
    private Dto dto(long viewer,ContentNotificationRepository.Row row){OwnerDecision decision;Long appealId=null;if(row.decisionId()!=null)decision=enforcement.ownerDecision(viewer,row.decisionId());else{var appeal=appeals.forNotification(viewer,row.appealEventId());decision=appeal.decision();appealId=appeal.id();}String content=decision.targetType().equals("POST")?"Bài viết":"Bình luận";String message=switch(row.type()){case "CONTENT_HIDDEN"->content+" của bạn đã được ẩn. Bạn có thể xem lý do và gửi khiếu nại.";case "CONTENT_RESTORED"->content+" của bạn đã được khôi phục.";case "APPEAL_RECEIVED"->"Đã nhận khiếu nại của bạn.";case "APPEAL_ACCEPTED"->"Khiếu nại đã được chấp nhận; nội dung gốc đã được khôi phục.";case "APPEAL_REJECTED"->"Khiếu nại của bạn đã bị từ chối. Xem chi tiết xử lý.";case "DELETE_REQUESTED"->content+" đang chờ xem xét xóa; bạn có thể gửi khiếu nại.";case "DELETE_CANCELLED"->"Đã hủy yêu cầu chờ xóa; nội dung vẫn đang ẩn.";default->content+" đã được xóa mềm theo quyết định của Admin.";};return new Dto(row.id(),row.type(),decision.targetType(),decision.targetId(),decision.id(),appealId,message,row.createdAt(),row.readAt());}
}
