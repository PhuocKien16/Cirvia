package vn.cirvia.chat.service;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.chat.repository.*;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.users.service.UserService;
import vn.cirvia.users.entity.UserStatus;
@Service public class ChatPushSourceService {
 private final ChatAuthorization auth;private final ChatMessageRepository messages;private final ChatParticipantRepository participants;private final BlockPolicyService blocks;private final UserService users;
 public ChatPushSourceService(ChatAuthorization auth,ChatMessageRepository messages,ChatParticipantRepository participants,BlockPolicyService blocks,UserService users){this.auth=auth;this.messages=messages;this.participants=participants;this.blocks=blocks;this.users=users;}
 @Transactional(readOnly=true) public boolean available(long viewer,long conversation,long message,boolean unread){
  auth.read(viewer,conversation);var m=messages.pushMetadata(message,conversation).orElse(null);if(m==null||m.getSenderId()==viewer||blocks.restricted(viewer,m.getSenderId())||users.findById(m.getSenderId()).getStatus()!=UserStatus.ACTIVE)return false;
  return participants.findByConversationIdAndUserId(conversation,viewer).filter(p->!unread||p.getLastReadSequence()<m.getSequence()).isPresent();
 }
}
