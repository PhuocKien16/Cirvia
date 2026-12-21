package vn.cirvia.chat.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.chat.entity.ChatConversation;
import vn.cirvia.chat.repository.ChatConversationRepository;
import vn.cirvia.common.exception.*;
import vn.cirvia.friends.service.FriendRequestService;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.service.*;

@Service
public class ChatAuthorization {
    private final ChatConversationRepository conversations;
    private final UserLockService locks;
    private final UserService users;
    private final BlockPolicyService blocks;
    private final FriendRequestService friends;
    public ChatAuthorization(ChatConversationRepository conversations, UserLockService locks, UserService users,
                             BlockPolicyService blocks, FriendRequestService friends) {
        this.conversations=conversations; this.locks=locks; this.users=users; this.blocks=blocks; this.friends=friends;
    }
    public static ResourceNotFoundException missing() { return new ResourceNotFoundException("Không tìm thấy cuộc trò chuyện hoặc media."); }
    public static long other(ChatConversation row, long actor) {
        if (row.getUserLowId()==actor) return row.getUserHighId();
        if (row.getUserHighId()==actor) return row.getUserLowId();
        throw missing();
    }
    public static void active(User actor) {
        if (actor.getStatus()!=UserStatus.ACTIVE) throw new ChatFailure(401,"UNAUTHORIZED","Vui lòng đăng nhập bằng tài khoản đang hoạt động.");
    }
    public ChatConversation read(long actor, long id) {
        if (id<1) throw missing();
        ChatConversation row=conversations.findById(id).orElseThrow(ChatAuthorization::missing);
        other(row,actor); active(users.findById(actor));
        return row;
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public Map<Long,User> lockUsers(long actor, long target) {
        if (actor<1 || target<1 || actor==target) throw new BadRequestException("Không thể trò chuyện với chính mình hoặc mã người dùng không hợp lệ.");
        Map<Long,User> pair=new HashMap<>();
        for (long id : new long[]{Math.min(actor,target),Math.max(actor,target)}) pair.put(id,locks.lockUser(id,false));
        active(pair.get(actor)); return pair;
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public void requireSend(long actor, long target, Map<Long,User> pair) {
        if (pair.get(target).getStatus()!=UserStatus.ACTIVE) throw new ForbiddenException("Không thể gửi tin đến tài khoản đang bị hạn chế.");
        blocks.requireInteraction(actor,target);
        friends.requireAcceptedForChat(actor,target);
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public ChatConversation lock(long actor, long id, boolean writing) {
        // Scalar projection avoids caching stale entity state before waiting on ordered User locks.
        var pair=conversations.pair(id).orElseThrow(ChatAuthorization::missing);
        long target;
        if (pair.getUserLowId()==actor) target=pair.getUserHighId();
        else if (pair.getUserHighId()==actor) target=pair.getUserLowId();
        else throw missing();
        var locked=lockUsers(actor,target);
        if (writing) requireSend(actor,target,locked);
        return conversations.lock(id).orElseThrow(ChatAuthorization::missing);
    }
}
