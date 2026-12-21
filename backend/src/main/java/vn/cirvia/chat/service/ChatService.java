package vn.cirvia.chat.service;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.context.ApplicationEventPublisher;
import vn.cirvia.chat.event.ChatChange;
import vn.cirvia.chat.dto.ChatDtos.*;
import vn.cirvia.chat.entity.*;
import vn.cirvia.chat.policy.ChatInput;
import vn.cirvia.chat.repository.*;
import vn.cirvia.common.exception.*;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.friends.service.FriendRequestService;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.service.UserService;

@Service
public class ChatService {
    private final ChatConversationRepository conversations;
    private final ChatParticipantRepository participants;
    private final ChatMessageRepository messages;
    private final ChatAttachmentRepository attachments;
    private final ChatAuthorization auth;
    private final UserService users;
    private final BlockPolicyService blocks;
    private final FriendRequestService friends;
    private final TransactionTemplate write;
    private final TransactionTemplate read;
    private final ApplicationEventPublisher events;
    private final vn.cirvia.posts.service.PostSharingService postSharing;
    private final vn.cirvia.stories.service.StoryAccessService storyAccess;
    private final vn.cirvia.stories.service.StoryService stories;

    public ChatService(ChatConversationRepository conversations, ChatParticipantRepository participants,
                       ChatMessageRepository messages, ChatAttachmentRepository attachments, ChatAuthorization auth,
                       UserService users, BlockPolicyService blocks, FriendRequestService friends, PlatformTransactionManager manager,
                       ApplicationEventPublisher events, vn.cirvia.posts.service.PostSharingService postSharing,
                       vn.cirvia.stories.service.StoryAccessService storyAccess,vn.cirvia.stories.service.StoryService stories) {
        this.conversations=conversations; this.participants=participants; this.messages=messages; this.attachments=attachments;
        this.auth=auth; this.users=users; this.blocks=blocks; this.friends=friends;
        this.events=events;
        this.postSharing=postSharing;
        this.storyAccess=storyAccess; this.stories=stories;
        this.write=new TransactionTemplate(manager); this.read=new TransactionTemplate(manager); this.read.setReadOnly(true);
        this.write.setIsolationLevel(org.springframework.transaction.TransactionDefinition.ISOLATION_READ_COMMITTED);
    }
    public static Instant now() { return Instant.now().truncatedTo(ChronoUnit.MICROS); }

    public Result<ConversationDto> start(long viewer, long recipient) {
        Result<Long> result;
        try { result=write.execute(tx -> startInside(viewer,recipient)); }
        catch (DataIntegrityViolationException failure) {
            // Only the canonical-pair race can be replayed. The failed transaction has already ended.
            if (failure.getMostSpecificCause().getMessage()==null
                    || !failure.getMostSpecificCause().getMessage().contains("uq_chat_pair")) throw failure;
            result=write.execute(tx -> startInside(viewer,recipient));
        }
        Result<Long> committed=Objects.requireNonNull(result);
        return new Result<>(read.execute(tx -> assemble(viewer,List.of(auth.read(viewer,committed.value()))).get(0)),committed.created());
    }
    private Result<Long> startInside(long viewer, long recipient) {
        var locked=auth.lockUsers(viewer,recipient);
        long low=Math.min(viewer,recipient), high=Math.max(viewer,recipient);
        var old=conversations.lockPair(low,high);
        if (old.isPresent()) return new Result<>(old.get().getId(),false);
        auth.requireSend(viewer,recipient,locked);
        var row=new ChatConversation(); Instant now=now();
        row.setUserLowId(low); row.setUserHighId(high); row.setLastActivityAt(now); row.setCreatedAt(now); row.setUpdatedAt(now);
        conversations.saveAndFlush(row);
        for (int slot=1; slot<=2; slot++) {
            var member=new ChatParticipant(); member.setConversationId(row.getId());
            member.setUserId(slot==1?low:high); member.setParticipantSlot(slot); member.setUserLowId(low); member.setUserHighId(high);
            member.setLastActivityAt(now); member.setJoinedAt(now); participants.save(member);
        }
        participants.flush();
        events.publishEvent(new ChatChange(ChatChange.Kind.CONVERSATION_UPDATED,row.getId(),viewer,low,high,null,0,now));
        return new Result<>(row.getId(),true);
    }
    @Transactional(readOnly=true)
    public ConversationPage inbox(long viewer, int page, int size) {
        if (page<0 || page>10000 || size<1 || size>50) throw ChatInput.bad();
        ChatAuthorization.active(users.findById(viewer));
        var rows=conversations.inbox(viewer,PageRequest.of(page,size));
        return new ConversationPage(assemble(viewer,rows.getContent()),page,size,rows.getTotalElements(),rows.getTotalPages());
    }
    @Transactional(readOnly=true)
    public ConversationDto detail(long viewer, long id) { return assemble(viewer,List.of(auth.read(viewer,id))).get(0); }

    @Transactional(readOnly=true)
    public MessageSlice history(long viewer, long id, Long before, int limit) {
        auth.read(viewer,id);
        if (limit<1 || limit>50 || (before!=null && before<1)) throw ChatInput.bad();
        var rows=messages.history(id,before,PageRequest.of(0,limit+1));
        boolean more=rows.size()>limit;
        var page=rows.subList(0,Math.min(limit,rows.size()));
        var members=participants.findByConversationIdIn(List.of(id));
        var media=mediaFor(page);
        return new MessageSlice(page.stream().map(m -> messageDto(m,members,media)).toList(),limit,more,
                more?page.get(page.size()-1).getMessageSequence():null);
    }
    @Transactional(isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public Result<MessageDto> send(long viewer, long id, SendRequest raw) {
        SendRequest input=ChatInput.message(raw);
        // History replays remain available after block/unfriend. New writes are checked below.
        var conversation=auth.lock(viewer,id,false);
        var existing=messages.findByConversationIdAndSenderIdAndClientMessageId(id,viewer,input.clientMessageId());
        if (existing.isPresent()) {
            var old=existing.get();
            if (!Objects.equals(old.getMessageType(),input.type()) || !Objects.equals(old.getBody(),input.body())
                    || !Objects.equals(old.getAttachmentId(),input.attachmentId())
                    || !Objects.equals(old.getSharedPostId(),input.sharedPostId())) throw new ConflictException("Mã gửi lại đã được dùng cho nội dung khác.");
            return new Result<>(messageDto(old,participants.findByConversationIdIn(List.of(id)),mediaFor(List.of(old))),false);
        }
        // Ordered User locks are already held; perform current block/friendship reads before mutation.
        auth.requireSend(viewer,ChatAuthorization.other(conversation,viewer),auth.lockUsers(viewer,ChatAuthorization.other(conversation,viewer)));
        if (input.sharedPostId()!=null) postSharing.requireShare(input.sharedPostId(),viewer,ChatAuthorization.other(conversation,viewer));
        Instant now=now();
        if (input.attachmentId()!=null) {
            var upload=attachments.lock(input.attachmentId(),id).orElseThrow(ChatAuthorization::missing);
            if (upload.getUploaderId()!=viewer) throw ChatAuthorization.missing();
            if (!upload.getMediaType().equals(input.type()) || !upload.getUploadStatus().equals("READY")
                    || upload.getExpiresAt()==null || !upload.getExpiresAt().isAfter(now)) {
                throw new ConflictException("Media chưa sẵn sàng, đã hết hạn hoặc đã được gửi.");
            }
            upload.setUploadStatus("ATTACHED"); upload.setAttachedAt(now); upload.setExpiresAt(null); upload.setUpdatedAt(now);
        }
        if (conversation.getLastMessageSequence()==Long.MAX_VALUE) throw new ConflictException("Cuộc trò chuyện đã đạt giới hạn lưu trữ.");
        long sequence=conversation.getLastMessageSequence()+1;
        var row=new ChatMessage(); row.setConversationId(id); row.setMessageSequence(sequence); row.setSenderId(viewer);
        row.setClientMessageId(input.clientMessageId()); row.setMessageType(input.type()); row.setBody(input.body());
        row.setAttachmentId(input.attachmentId()); row.setSharedPostId(input.sharedPostId()); row.setCreatedAt(now);
        messages.saveAndFlush(row);
        conversation.setLastMessageSequence(sequence); conversation.setLastActivityAt(now); conversation.setUpdatedAt(now);
        participants.activity(id,now);
        // Sending never advances the sender's read watermark. Replays return above without emitting again.
        events.publishEvent(new ChatChange(ChatChange.Kind.MESSAGE_CREATED,id,viewer,conversation.getUserLowId(),
                conversation.getUserHighId(),row.getId(),sequence,now));
        return new Result<>(messageDto(row,participants.findByConversationIdIn(List.of(id)),mediaFor(List.of(row))),true);
    }
    @Transactional(isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public ReadStateDto markRead(long viewer, long id, long messageId) {
        var conversation=auth.lock(viewer,id,false);
        var target=messages.findByIdAndConversationId(messageId,id).orElseThrow(ChatInput::bad);
        var member=participants.lockMember(id,viewer).orElseThrow(ChatAuthorization::missing);
        if (target.getMessageSequence()>member.getLastReadSequence()) {
            member.setLastReadSequence(target.getMessageSequence()); member.setLastReadAt(now());
            events.publishEvent(new ChatChange(ChatChange.Kind.MESSAGE_READ,id,viewer,conversation.getUserLowId(),
                    conversation.getUserHighId(),target.getId(),member.getLastReadSequence(),member.getLastReadAt()));
        }
        long sequence=member.getLastReadSequence();
        Long pointer=sequence==0?null:messages.findByConversationIdAndMessageSequence(id,sequence).orElseThrow(ChatAuthorization::missing).getId();
        return new ReadStateDto(id,pointer,sequence,member.getLastReadAt(),
                messages.countByConversationIdAndSenderIdNotAndMessageSequenceGreaterThan(id,viewer,sequence));
    }

    private List<ConversationDto> assemble(long viewer, List<ChatConversation> rows) {
        if (rows.isEmpty()) return List.of();
        var ids=rows.stream().map(ChatConversation::getId).toList();
        var peerIds=rows.stream().map(c -> ChatAuthorization.other(c,viewer)).toList();
        var people=users.findUsers(peerIds).stream().collect(Collectors.toMap(User::getId,Function.identity()));
        var blocked=blocks.blockedUsers(viewer,peerIds); var accepted=friends.acceptedTargets(viewer,peerIds);
        var members=participants.findByConversationIdIn(ids);
        var latest=messages.latest(ids); var media=mediaFor(latest);
        var last=latest.stream().collect(Collectors.toMap(ChatMessage::getConversationId,Function.identity()));
        var unread=messages.unread(viewer,ids).stream().collect(Collectors.toMap(ChatMessageRepository.Unread::getConversationId,ChatMessageRepository.Unread::getUnreadCount));
        Map<Long,List<ChatParticipant>> memberMap=members.stream().collect(Collectors.groupingBy(ChatParticipant::getConversationId));
        return rows.stream().map(c -> {
            long peerId=ChatAuthorization.other(c,viewer); var peer=people.get(peerId);
            boolean available=peer!=null && peer.getStatus()==UserStatus.ACTIVE && !blocked.contains(peerId);
            var pair=memberMap.getOrDefault(c.getId(),List.of());
            long mine=pair.stream().filter(p -> p.getUserId()==viewer).findFirst().orElseThrow(ChatAuthorization::missing).getLastReadSequence();
            long theirs=pair.stream().filter(p -> p.getUserId()==peerId).findFirst().orElseThrow(ChatAuthorization::missing).getLastReadSequence();
            return new ConversationDto(c.getId(),new PeerDto(peerId,available,available?peer.getDisplayName():null,available?peer.getAvatarId():null),
                    c.getCreatedAt(),c.getLastActivityAt(),last.containsKey(c.getId())?messageDto(last.get(c.getId()),pair,media):null,
                    unread.getOrDefault(c.getId(),0L),available && accepted.contains(peerId),mine,theirs);
        }).toList();
    }
    private Map<Long,ChatAttachment> mediaFor(Collection<ChatMessage> rows) {
        var ids=rows.stream().map(ChatMessage::getAttachmentId).filter(Objects::nonNull).distinct().toList();
        return ids.isEmpty()?Map.of():attachments.findAllById(ids).stream().collect(Collectors.toMap(ChatAttachment::getId,Function.identity()));
    }
    @Transactional(readOnly=true)
    public MessageDto realtimeMessage(long viewer,long conversation,long id) {
        auth.read(viewer,conversation);
        var row=messages.findForRealtime(id,conversation).orElseThrow(ChatAuthorization::missing);
        return messageDto(row,participants.findByConversationIdIn(List.of(conversation)),mediaFor(List.of(row)));
    }
    private MessageDto messageDto(ChatMessage row, List<ChatParticipant> members, Map<Long,ChatAttachment> media) {
        long receiverRead=members.stream().filter(p -> p.getConversationId().equals(row.getConversationId()) && !p.getUserId().equals(row.getSenderId()))
                .findFirst().orElseThrow(ChatAuthorization::missing).getLastReadSequence();
        return new MessageDto(row.getId(),row.getConversationId(),row.getMessageSequence(),row.getSenderId(),row.getClientMessageId(),
                row.getMessageType(),row.getBody(),row.getAttachmentId()==null?null:attachmentDto(media.get(row.getAttachmentId())),
                row.getSharedPostId(),row.getStoryId(),row.getCreatedAt(),receiverRead>=row.getMessageSequence());
    }
    @Transactional(readOnly=true, isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public List<SharedPostDto> sharedPosts(long viewer, long conversation, List<Long> messageIds) {
        auth.read(viewer,conversation);
        if (messageIds==null || messageIds.isEmpty() || messageIds.size()>50
                || messageIds.stream().anyMatch(id -> id==null || id<1)) throw ChatInput.bad();
        var ids=new LinkedHashSet<>(messageIds);
        var rows=messages.sharedPosts(conversation,ids);
        if (rows.size()!=ids.size()) throw ChatAuthorization.missing();
        var previews=postSharing.previews(viewer,rows.stream().map(ChatMessage::getSharedPostId).distinct().toList());
        return rows.stream().map(row -> {
            var preview=previews.get(row.getSharedPostId());
            return new SharedPostDto(row.getId(),row.getSharedPostId(),preview!=null,
                    preview==null?null:preview.authorDisplayName(),preview==null?null:preview.textExcerpt(),
                    preview==null?null:preview.thumbnailUrl());
        }).toList();
    }
    public static AttachmentDto attachmentDto(ChatAttachment row) {
        if (row==null || (!row.getUploadStatus().equals("READY") && !row.getUploadStatus().equals("ATTACHED"))) return null;
        return new AttachmentDto(row.getId(),row.getMediaType(),row.getMimeType(),row.getSizeBytes(),row.getWidth(),row.getHeight(),
                row.getDurationMs(),row.getRotationDegrees(),"/api/v1/conversations/"+row.getConversationId()+"/attachments/"+row.getId()+"/content");
    }

    /** Transaction/retry starts here; a failed pair-creation transaction is never reused. */
    public Result<MessageDto> replyStory(long viewer,long story,String rawKey,String rawBody) {
        String key=ChatInput.key(rawKey),body=ChatInput.text(rawBody,true);
        long owner=storyAccess.owner(story);
        if (viewer==owner) throw vn.cirvia.stories.service.StoryFailure.missing();
        try { return Objects.requireNonNull(write.execute(tx -> replyStoryInside(viewer,owner,story,key,body))); }
        catch (DataIntegrityViolationException failure) {
            String cause=failure.getMostSpecificCause().getMessage();
            if (cause==null || !cause.contains("uq_chat_pair")) throw failure;
            return Objects.requireNonNull(write.execute(tx -> replyStoryInside(viewer,owner,story,key,body)));
        }
    }
    private Result<MessageDto> replyStoryInside(long viewer,long owner,long story,String key,String body) {
        long id=startInside(viewer,owner).value();
        var conversation=auth.lock(viewer,id,false);
        var existing=messages.findByConversationIdAndSenderIdAndClientMessageId(id,viewer,key);
        if (existing.isPresent()) {
            var old=existing.get();
            if (!"STORY_REPLY".equals(old.getMessageType()) || !Objects.equals(old.getStoryId(),story) || !Objects.equals(old.getBody(),body)) {
                throw new ConflictException("Mã gửi lại đã được dùng cho nội dung khác.");
            }
            return new Result<>(messageDto(old,participants.findByConversationIdIn(List.of(id)),Map.of()),false);
        }
        auth.requireSend(viewer,owner,auth.lockUsers(viewer,owner));
        if (conversation.getLastMessageSequence()==Long.MAX_VALUE) throw new ConflictException("Cuộc trò chuyện đã đạt giới hạn lưu trữ.");
        // Final expiry check follows all locks, immediately before persistence.
        storyAccess.requireReply(viewer,owner,story);
        long sequence=conversation.getLastMessageSequence()+1; Instant now=now();
        var row=new ChatMessage(); row.setConversationId(id); row.setMessageSequence(sequence); row.setSenderId(viewer);
        row.setClientMessageId(key); row.setMessageType("STORY_REPLY"); row.setBody(body); row.setStoryId(story); row.setCreatedAt(now);
        messages.saveAndFlush(row); conversation.setLastMessageSequence(sequence); conversation.setLastActivityAt(now); conversation.setUpdatedAt(now);
        participants.activity(id,now);
        events.publishEvent(new ChatChange(ChatChange.Kind.MESSAGE_CREATED,id,viewer,conversation.getUserLowId(),conversation.getUserHighId(),row.getId(),sequence,now));
        return new Result<>(messageDto(row,participants.findByConversationIdIn(List.of(id)),Map.of()),true);
    }
    @Transactional(readOnly=true,isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public List<vn.cirvia.stories.dto.StoryDtos.Preview> storyReplies(long viewer,long conversation,List<Long> messageIds) {
        auth.read(viewer,conversation);
        if (messageIds==null || messageIds.isEmpty() || messageIds.size()>50 || messageIds.stream().anyMatch(id -> id==null || id<1)) throw ChatInput.bad();
        var ids=new LinkedHashSet<>(messageIds); var rows=messages.storyReplies(conversation,ids);
        if (rows.size()!=ids.size()) throw ChatAuthorization.missing();
        return rows.stream().map(row -> {
            vn.cirvia.stories.dto.StoryDtos.Detail detail=null;
            if (row.getStoryId()!=null) detail=stories.preview(viewer,row.getStoryId());
            return new vn.cirvia.stories.dto.StoryDtos.Preview(row.getId(),row.getStoryId(),detail!=null,detail);
        }).toList();
    }
}
