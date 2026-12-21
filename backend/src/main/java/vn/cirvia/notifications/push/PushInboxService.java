package vn.cirvia.notifications.push;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.enforcement.EnforcementModels.Page;
import vn.cirvia.enforcement.service.EnforcementService;
import vn.cirvia.notifications.push.PushModels.*;
@Service public class PushInboxService {
 private final PushRepository repository;private final PushDeviceService devices;
 public PushInboxService(PushRepository repository,PushDeviceService devices){this.repository=repository;this.devices=devices;}
 @Transactional(readOnly=true) public Page<ActivityNotice> list(long viewer,int page,int size){devices.ready();EnforcementService.paging(page,size);long total=repository.activityCount(viewer,false);return new Page<>(repository.activities(viewer,page,size).stream().map(e->new ActivityNotice(e.id(),e.kind(),PushAccessService.preview(e.kind()),e.post(),e.comment(),e.at(),e.readAt())).toList(),total,(total+size-1)/size,page,size);}
 @Transactional(readOnly=true) public long unread(long viewer){devices.ready();return repository.activityCount(viewer,true);}
 @Transactional public void read(long viewer,long id){devices.ready();if(!repository.activityVisible(viewer,id))throw PushAccessService.missing();repository.mark(viewer,id);}
}
