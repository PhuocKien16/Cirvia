package vn.cirvia.chat.service;

import java.io.InputStream;
import java.time.*;
import java.util.*;
import org.springframework.core.io.Resource;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.*;
import vn.cirvia.chat.dto.ChatDtos.*;
import vn.cirvia.chat.entity.ChatAttachment;
import vn.cirvia.chat.media.*;
import vn.cirvia.chat.policy.ChatInput;
import vn.cirvia.chat.repository.*;
import vn.cirvia.common.exception.ConflictException;

@Service
public class ChatMediaService {
    private final ChatAuthorization auth;
    private final ChatAttachmentRepository attachments;
    private final ChatMessageRepository messages;
    private final PrivateChatStorage storage;
    private final ChatMediaInspector inspector;
    private final TransactionTemplate tx;
    private final boolean cleanupEnabled;
    private static final Duration TTL=Duration.ofHours(24), LEASE=Duration.ofMinutes(5);
    public record Content(Resource resource, AttachmentDto metadata) {}
    private record Ticket(long id, long conversation, long uploader, long version, String key,
                          String type, String mime, long size, String sha, UploadDto replay) {}
    public ChatMediaService(ChatAuthorization auth, ChatAttachmentRepository attachments, ChatMessageRepository messages,
                            PrivateChatStorage storage, ChatMediaInspector inspector, PlatformTransactionManager manager,
                            @Value("${app.chat.cleanup-enabled:true}") boolean cleanupEnabled) {
        this.auth=auth; this.attachments=attachments; this.messages=messages; this.storage=storage;
        this.inspector=inspector; this.tx=new TransactionTemplate(manager); this.cleanupEnabled=cleanupEnabled;
        this.tx.setIsolationLevel(org.springframework.transaction.TransactionDefinition.ISOLATION_READ_COMMITTED);
    }
    @Transactional(isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public Result<UploadDto> init(long viewer, long conversation, InitRequest input) {
        String key=ChatInput.key(input.clientUploadId());
        ChatMediaInspector.declaration(input.type(),input.mimeType(),input.sizeBytes());
        auth.lock(viewer,conversation,true);
        var prior=attachments.findByConversationIdAndUploaderIdAndClientUploadId(conversation,viewer,key);
        if (prior.isPresent()) {
            var old=prior.get();
            if (!old.getMediaType().equals(input.type()) || !old.getDeclaredMimeType().equals(input.mimeType()) || old.getDeclaredSizeBytes()!=input.sizeBytes()) {
                throw new ConflictException("Mã upload đã được dùng cho media khác.");
            }
            return new Result<>(dto(old),false);
        }
        inspector.available(input.type());
        Instant now=ChatService.now();
        if (attachments.countByUploaderIdAndUploadStatusInAndExpiresAtAfter(viewer,List.of("PENDING","UPLOADING","READY"),now)>=10) {
            throw new ConflictException("Tối đa 10 media chưa gửi trong 24 giờ; hãy gửi hoặc chờ hết hạn.");
        }
        var row=new ChatAttachment(); row.setConversationId(conversation); row.setUploaderId(viewer); row.setClientUploadId(key);
        row.setMediaType(input.type()); row.setDeclaredMimeType(input.mimeType()); row.setDeclaredSizeBytes(input.sizeBytes());
        row.setUploadStatus("PENDING"); row.setCreatedAt(now); row.setUpdatedAt(now); row.setExpiresAt(now.plus(TTL));
        attachments.saveAndFlush(row); return new Result<>(dto(row),true);
    }
    public UploadDto upload(long viewer, long conversation, long id, String mime, Long length, String checksum, InputStream input) {
        if (length==null || length<0) throw new ChatFailure(411,"LENGTH_REQUIRED","Cần Content-Length khi upload media.");
        if (checksum==null || !checksum.matches("[a-fA-F0-9]{64}")) throw ChatInput.bad();
        String sha=checksum.toLowerCase(Locale.ROOT);
        String actualMime;
        try {
            var parsed=org.springframework.http.MediaType.parseMediaType(mime);
            actualMime=(parsed.getType()+"/"+parsed.getSubtype()).toLowerCase(Locale.ROOT);
        } catch (IllegalArgumentException failure) { throw ChatMediaInspector.unsupported(); }
        // Parameters such as charset do not describe binary media format; actual bytes are inspected below.
        Ticket ticket=tx.execute(status -> prepare(viewer,conversation,id,actualMime,length,sha));
        if (ticket.replay()!=null) return ticket.replay();
        try {
            var temporary=storage.receive(ticket.key(),input,ticket.size(),ticket.sha());
            var metadata=inspector.inspect(temporary,ticket.type(),ticket.mime());
            return tx.execute(status -> complete(ticket,metadata));
        } catch (RuntimeException failure) {
            // A commit acknowledgement can fail after READY actually committed. Reconcile first; never delete
            // committed bytes, or guess the outcome while the database is unavailable.
            try {
                if (Boolean.TRUE.equals(tx.execute(status -> fail(ticket)))) storage.discardGeneration(ticket.key());
            } catch (RuntimeException ignored) { /* preserve private bytes; lease/expiry cleanup retries safely */ }
            throw failure;
        }
    }
    private Ticket prepare(long viewer, long conversation, long id, String mime, long length, String sha) {
        auth.lock(viewer,conversation,true);
        var row=owned(viewer,conversation,id,true); Instant now=ChatService.now();
        if (!row.getDeclaredMimeType().equals(mime) || row.getDeclaredSizeBytes()!=length) throw ChatInput.bad();
        ChatMediaInspector.declaration(row.getMediaType(),mime,length);
        if (row.getUploadStatus().equals("READY") || row.getUploadStatus().equals("ATTACHED")) {
            if (!sha.equals(row.getSha256())) throw new ConflictException("Nội dung upload gửi lại khác với media đã lưu.");
            if (row.getExpiresAt()!=null && !row.getExpiresAt().isAfter(now)) throw new ConflictException("Media đã hết hạn.");
            return new Ticket(id,conversation,viewer,row.getUploadVersion(),row.getStorageKey(),row.getMediaType(),mime,length,sha,dto(row));
        }
        if (row.getExpiresAt()==null || !row.getExpiresAt().isAfter(now) || row.getUploadStatus().equals("EXPIRED")) throw new ConflictException("Media đã hết hạn.");
        if (row.getUploadStatus().equals("UPLOADING") && row.getUploadLeaseUntil()!=null && row.getUploadLeaseUntil().isAfter(now)) {
            throw new ConflictException("Media đang được upload; hãy thử lại sau.");
        }
        inspector.available(row.getMediaType());
        String key=UUID.randomUUID()+".bin";
        // Remove an abandoned generation only after commit; it can never become READY after this version changes.
        String abandoned=row.getStorageKey();
        afterCommit(() -> storage.discardGeneration(abandoned));
        row.setUploadVersion(Math.addExact(row.getUploadVersion(),1)); row.setStorageKey(key);
        row.setUploadStatus("UPLOADING"); row.setUploadLeaseUntil(now.plus(LEASE)); row.setUpdatedAt(now);
        return new Ticket(id,conversation,viewer,row.getUploadVersion(),key,row.getMediaType(),mime,length,sha,null);
    }
    private UploadDto complete(Ticket ticket, ChatMediaInspector.Metadata metadata) {
        auth.lock(ticket.uploader(),ticket.conversation(),true);
        var row=owned(ticket.uploader(),ticket.conversation(),ticket.id(),true); Instant now=ChatService.now();
        if (row.getUploadVersion()!=ticket.version() || !Objects.equals(row.getStorageKey(),ticket.key()) || !row.getUploadStatus().equals("UPLOADING")
                || row.getUploadLeaseUntil()==null || !row.getUploadLeaseUntil().isAfter(now) || !row.getExpiresAt().isAfter(now)) {
            throw new ConflictException("Phiên upload đã hết hạn hoặc thay đổi.");
        }
        if (metadata.bytes()!=ticket.size() || !metadata.mime().equals(ticket.mime())) throw ChatInput.bad();
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override public void afterCompletion(int status) { if (status==STATUS_ROLLED_BACK) storage.discardGeneration(ticket.key()); }
        });
        storage.promote(ticket.key());
        row.setMimeType(metadata.mime()); row.setSizeBytes(metadata.bytes()); row.setSha256(ticket.sha());
        row.setWidth(metadata.width()); row.setHeight(metadata.height()); row.setDurationMs(metadata.durationMs());
        row.setRotationDegrees(metadata.rotation()); row.setVideoCodec(metadata.videoCodec()); row.setAudioCodec(metadata.audioCodec());
        row.setUploadStatus("READY"); row.setUploadLeaseUntil(null); row.setUpdatedAt(now);
        attachments.flush(); return dto(row);
    }
    private boolean fail(Ticket ticket) {
        var row=attachments.lock(ticket.id(),ticket.conversation()).orElse(null);
        if (row!=null && Objects.equals(row.getStorageKey(),ticket.key())
                && (row.getUploadStatus().equals("READY") || row.getUploadStatus().equals("ATTACHED"))) return false;
        if (row!=null && row.getUploadVersion()==ticket.version() && Objects.equals(row.getStorageKey(),ticket.key()) && row.getUploadStatus().equals("UPLOADING")) {
            row.setUploadStatus("FAILED"); row.setUploadLeaseUntil(null); row.setUpdatedAt(ChatService.now());
        }
        return true;
    }
    private ChatAttachment owned(long viewer, long conversation, long id, boolean locking) {
        var row=(locking?attachments.lock(id,conversation):attachments.findByIdAndConversationId(id,conversation)).orElseThrow(ChatAuthorization::missing);
        if (row.getUploaderId()!=viewer) throw ChatAuthorization.missing(); return row;
    }
    @Transactional(readOnly=true)
    public UploadDto metadata(long viewer, long conversation, long id) { return dto(readable(viewer,conversation,id,false)); }
    @Transactional(readOnly=true)
    public Content content(long viewer, long conversation, long id) {
        var row=readable(viewer,conversation,id,true);
        return new Content(storage.resource(row.getStorageKey(),row.getSizeBytes()),ChatService.attachmentDto(row));
    }
    private ChatAttachment readable(long viewer, long conversation, long id, boolean bytes) {
        auth.read(viewer,conversation);
        var row=attachments.findByIdAndConversationId(id,conversation).orElseThrow(ChatAuthorization::missing);
        boolean attached=row.getUploadStatus().equals("ATTACHED") && messages.existsByAttachmentId(id);
        boolean owner=row.getUploaderId()==viewer;
        if (!attached && (!owner || row.getExpiresAt()==null || !row.getExpiresAt().isAfter(ChatService.now()))) throw ChatAuthorization.missing();
        if (bytes && !attached && !row.getUploadStatus().equals("READY")) throw ChatAuthorization.missing();
        return row;
    }
    private UploadDto dto(ChatAttachment row) {
        return new UploadDto(row.getId(),row.getConversationId(),row.getMediaType(),row.getUploadStatus(),row.getExpiresAt(),ChatService.attachmentDto(row));
    }
    private static void afterCommit(Runnable work) {
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() { @Override public void afterCommit() { work.run(); } });
    }
    @Scheduled(fixedDelayString="${app.chat.cleanup-delay-ms:60000}",initialDelayString="${app.chat.cleanup-delay-ms:60000}")
    public void cleanup() {
        if (!cleanupEnabled) return;
        var candidates=tx.execute(status -> attachments.expired(ChatService.now(),PageRequest.of(0,100)));
        for (long id:candidates) {
            try { String key=tx.execute(status -> {
                var row=attachments.lockById(id).orElse(null); Instant now=ChatService.now();
                if (row==null || row.getUploadStatus().equals("ATTACHED") || row.getExpiresAt()==null || row.getExpiresAt().isAfter(now)
                        || (row.getUploadLeaseUntil()!=null && row.getUploadLeaseUntil().isAfter(now)) || messages.existsByAttachmentId(id)) return null;
                row.setUploadStatus("EXPIRED"); row.setUploadLeaseUntil(null); row.setUpdatedAt(now);
                return row.getStorageKey();
            });
                if (key!=null && storage.discardGeneration(key)) tx.executeWithoutResult(status -> {
                    var row=attachments.lockById(id).orElse(null);
                    if (row!=null && row.getUploadStatus().equals("EXPIRED") && key.equals(row.getStorageKey())) row.setStorageKey(null);
                });
            } catch (RuntimeException ignored) { /* fixed messages only; next run retries without changing attached media */ }
        }
    }
}
