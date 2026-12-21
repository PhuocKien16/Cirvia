package vn.cirvia.notifications.push;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.chat.service.ChatPushSourceService;
import vn.cirvia.notifications.service.*;
import vn.cirvia.notifications.push.PushModels.*;
import vn.cirvia.common.exception.ResourceNotFoundException;
@Service public class PushAccessService {
 private final PushRepository repository;private final ChatPushSourceService chat;private final FriendNotificationService friends;private final ContentNotificationService content;
 public PushAccessService(PushRepository repository,ChatPushSourceService chat,FriendNotificationService friends,ContentNotificationService content){this.repository=repository;this.chat=chat;this.friends=friends;this.content=content;}
 @Transactional(readOnly=true) public boolean available(Event e,boolean unread){
  try {return switch(e.kind()){
   case "CHAT"->e.conversation()!=null&&chat.available(e.recipient(),e.conversation(),e.source(),unread);
   case "FRIEND"->friends.availableForPush(e.recipient(),e.source(),unread);
   case "CONTENT"->content.availableForPush(e.recipient(),e.source(),unread);
   default->(!unread||e.readAt()==null)&&repository.activityVisible(e.recipient(),e.id());
  };}catch(ResourceNotFoundException|vn.cirvia.common.exception.ForbiddenException|vn.cirvia.chat.service.ChatFailure denied){return false;}
 }
 @Transactional(readOnly=true) public Route resolve(long viewer,long id){var e=repository.event(id).filter(n->n.recipient()==viewer).orElseThrow(PushAccessService::missing);if(!available(e,false))throw missing();return switch(e.kind()){
  case "CHAT"->new Route("CHAT",e.conversation(),null,null);
  case "FRIEND"->new Route("NOTIFICATIONS",e.source(),null,null);
  case "CONTENT"->new Route("DECISION",content.get(viewer,e.source()).decisionId(),null,null);
  default->new Route("POST",e.post(),e.post(),e.comment());
 };}
 static ResourceNotFoundException missing(){return new ResourceNotFoundException("Thông báo không còn khả dụng.");}
 public static String preview(String kind){return switch(kind){case "CHAT"->"Bạn có tin nhắn mới";case "FRIEND"->"Bạn có cập nhật kết bạn";case "CONTENT"->"Có cập nhật về nội dung và khiếu nại của bạn";case "COMMENT"->"Có bình luận mới trong bài viết của bạn";default->"Có cảm xúc mới với nội dung của bạn";};}
}
