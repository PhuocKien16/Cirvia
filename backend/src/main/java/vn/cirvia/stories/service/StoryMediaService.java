package vn.cirvia.stories.service;

import java.io.*;
import java.time.*;
import java.util.*;
import org.springframework.core.io.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.*;
import org.springframework.transaction.annotation.*;
import org.springframework.transaction.support.*;
import vn.cirvia.chat.dto.ChatDtos.Result;
import vn.cirvia.chat.media.*;
import vn.cirvia.chat.policy.ChatInput;
import vn.cirvia.chat.service.ChatFailure;
import vn.cirvia.common.exception.ConflictException;
import vn.cirvia.stories.dto.StoryDtos.*;
import vn.cirvia.stories.entity.StoryUpload;
import vn.cirvia.stories.repository.StoryUploadRepository;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.service.UserLockService;

@Service
public class StoryMediaService {
    private final StoryUploadRepository uploads;
    private final UserLockService users;
    private final PrivateMediaFacade files;
    private final StoryClock clock;
    private final StoryAccessService access;
    private final TransactionTemplate tx;
    private record Ticket(long id,long owner,long version,String key,String type,String mime,long bytes,String sha,Upload replay) {}
    public record Content(Resource resource,Media media) {}
    public StoryMediaService(StoryUploadRepository uploads,UserLockService users,PrivateMediaFacade files,StoryClock clock,
                             StoryAccessService access,PlatformTransactionManager manager) {
        this.uploads=uploads; this.users=users; this.files=files; this.clock=clock; this.access=access;
        tx=new TransactionTemplate(manager); tx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
    }
    static void declaration(String type,String mime,long bytes) {
        if (!"IMAGE".equals(type) && !"VIDEO".equals(type)) throw ChatMediaInspector.unsupported();
        ChatMediaInspector.declaration(type,mime,bytes);
        if ("VIDEO".equals(type) && bytes>10L*1024*1024) throw new ChatFailure(413,"MEDIA_TOO_LARGE","Media vượt giới hạn cho phép.");
    }
    void lockOwner(long viewer) {
        if (users.lockUser(viewer,false).getStatus()!=UserStatus.ACTIVE) throw StoryFailure.missing();
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Result<Upload> init(long viewer,InitRequest input) {
        var key=ChatInput.key(input.clientUploadId()); declaration(input.type(),input.mimeType(),input.sizeBytes());
        lockOwner(viewer);
        var prior=uploads.findByUploaderIdAndClientUploadId(viewer,key);
        if (prior.isPresent()) {
            var row=prior.get();
            if (!row.getMediaType().equals(input.type()) || !row.getDeclaredMimeType().equals(input.mimeType()) || row.getDeclaredSizeBytes()!=input.sizeBytes()) throw conflict();
            return new Result<>(dto(row),false);
        }
        var now=clock.now();
        if (uploads.countByUploaderIdAndCreatedAtAfter(viewer,now.minus(Duration.ofHours(24)))>=10) throw StoryFailure.quota();
        files.available(input.type());
        var row=new StoryUpload(); row.setUploaderId(viewer); row.setClientUploadId(key); row.setMediaType(input.type());
        row.setDeclaredMimeType(input.mimeType()); row.setDeclaredSizeBytes(input.sizeBytes()); row.setUploadStatus("PENDING");
        row.setCreatedAt(now); row.setUpdatedAt(now); row.setExpiresAt(now.plus(Duration.ofHours(1)));
        uploads.saveAndFlush(row); return new Result<>(dto(row),true);
    }
    public Upload upload(long viewer,long id,String mime,Long length,String checksum,InputStream input) {
        if (length==null) throw new ChatFailure(411,"LENGTH_REQUIRED","Cần Content-Length khi tải lên.");
        if (checksum==null || !checksum.matches("[a-fA-F0-9]{64}")) throw ChatInput.bad();
        String normalized;
        try { var type=org.springframework.http.MediaType.parseMediaType(mime); normalized=type.getType()+"/"+type.getSubtype(); }
        catch (IllegalArgumentException failure) { throw ChatMediaInspector.unsupported(); }
        var ticket=tx.execute(status -> prepare(viewer,id,normalized.toLowerCase(Locale.ROOT),length,checksum.toLowerCase(Locale.ROOT)));
        if (ticket.replay()!=null) return ticket.replay();
        try {
            var metadata=files.receiveStory(ticket.key(),input,ticket.bytes(),ticket.sha(),ticket.type(),ticket.mime());
            return tx.execute(status -> complete(ticket,metadata));
        } catch (RuntimeException failure) {
            // Reconcile an uncertain commit before deleting anything that could already be published.
            try { if (Boolean.TRUE.equals(tx.execute(status -> fail(ticket)))) files.discard(ticket.key()); }
            catch (RuntimeException ignored) { /* keep row/key for bounded cleanup retry */ }
            throw failure;
        }
    }
    private Ticket prepare(long viewer,long id,String mime,long bytes,String sha) {
        lockOwner(viewer); var row=owned(viewer,id,true); var now=clock.now();
        if (!row.getDeclaredMimeType().equals(mime) || row.getDeclaredSizeBytes()!=bytes) throw ChatInput.bad();
        declaration(row.getMediaType(),mime,bytes);
        if (Set.of("READY","ATTACHED").contains(row.getUploadStatus())) {
            if (!sha.equals(row.getSha256())) throw conflict();
            if (row.getExpiresAt()!=null && !row.getExpiresAt().isAfter(now)) throw conflict();
            return new Ticket(id,viewer,row.getUploadVersion(),row.getStorageKey(),row.getMediaType(),mime,bytes,sha,dto(row));
        }
        if (row.getExpiresAt()==null || !row.getExpiresAt().isAfter(now) || row.getUploadStatus().equals("EXPIRED")) throw conflict();
        if (row.getUploadLeaseUntil()!=null && row.getUploadLeaseUntil().isAfter(now)) throw conflict();
        files.available(row.getMediaType());
        if (!files.discard(row.getStorageKey())) throw ChatFailure.unavailable();
        row.setStorageKey(UUID.randomUUID()+".bin"); row.setUploadVersion(Math.addExact(row.getUploadVersion(),1));
        row.setUploadStatus("UPLOADING"); row.setUploadLeaseUntil(now.plus(Duration.ofMinutes(5))); row.setUpdatedAt(now);
        return new Ticket(id,viewer,row.getUploadVersion(),row.getStorageKey(),row.getMediaType(),mime,bytes,sha,null);
    }
    private Upload complete(Ticket ticket,ChatMediaInspector.Metadata data) {
        lockOwner(ticket.owner()); var row=owned(ticket.owner(),ticket.id(),true); var now=clock.now();
        if (!row.getUploadStatus().equals("UPLOADING") || row.getUploadVersion()!=ticket.version() || !Objects.equals(row.getStorageKey(),ticket.key())
                || row.getUploadLeaseUntil()==null || !row.getUploadLeaseUntil().isAfter(now) || !row.getExpiresAt().isAfter(now)) throw conflict();
        if (data.bytes()!=ticket.bytes() || !data.mime().equals(ticket.mime())) throw conflict();
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override public void afterCompletion(int status) { if (status==STATUS_ROLLED_BACK) files.discard(ticket.key()); }
        });
        files.promote(ticket.key()); row.setMimeType(data.mime()); row.setSizeBytes(data.bytes()); row.setSha256(ticket.sha());
        row.setWidth(data.width()); row.setHeight(data.height()); row.setDurationMs(data.durationMs()); row.setRotationDegrees(data.rotation());
        row.setVideoCodec(data.videoCodec()); row.setAudioCodec(data.audioCodec()); row.setUploadStatus("READY");
        row.setUploadLeaseUntil(null); row.setUpdatedAt(now); uploads.flush(); return dto(row);
    }
    private boolean fail(Ticket ticket) {
        var row=uploads.lock(ticket.id()).orElse(null);
        if (row!=null && Objects.equals(row.getStorageKey(),ticket.key()) && Set.of("READY","ATTACHED").contains(row.getUploadStatus())) return false;
        if (row!=null && row.getUploadVersion()==ticket.version() && Objects.equals(row.getStorageKey(),ticket.key()) && row.getUploadStatus().equals("UPLOADING")) {
            row.setUploadStatus("FAILED"); row.setUploadLeaseUntil(null); row.setUpdatedAt(clock.now());
        }
        return true;
    }
    StoryUpload owned(long viewer,long id,boolean lock) {
        var row=(lock?uploads.lock(id):uploads.findById(id)).orElseThrow(StoryFailure::missing);
        if (row.getUploaderId()!=viewer) throw StoryFailure.missing(); return row;
    }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Upload metadata(long viewer,long id) {
        if (!access.visible(viewer,viewer)) throw StoryFailure.missing();
        return dto(owned(viewer,id,false));
    }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Content content(long viewer,long id) {
        var story=access.require(viewer,id); var upload=uploads.findById(story.getUploadId()).orElseThrow(StoryFailure::missing);
        var resource=files.resource(upload.getStorageKey(),upload.getSizeBytes());
        Resource expiring=new AbstractResource() {
            @Override public String getDescription() { return "Authorized expiring Story media"; }
            @Override public long contentLength() { return upload.getSizeBytes(); }
            @Override public InputStream getInputStream() throws IOException {
                if (!clock.now().isBefore(story.getExpiresAt())) throw new IOException("Story unavailable");
                return new FilterInputStream(resource.getInputStream()) {
                    private void check() throws IOException { if (!clock.now().isBefore(story.getExpiresAt())) { super.close(); throw new IOException("Story unavailable"); } }
                    @Override public int read() throws IOException { check(); return super.read(); }
                    @Override public int read(byte[] b,int off,int len) throws IOException { check(); return in.read(b,off,len); }
                    @Override public long skip(long n) throws IOException { check(); return in.skip(n); }
                };
            }
        };
        return new Content(expiring,media(upload,"/api/v1/stories/"+id+"/content"));
    }
    public static Media media(StoryUpload row,String path) {
        if (!Set.of("READY","ATTACHED").contains(row.getUploadStatus())) return null;
        return new Media(row.getMediaType(),row.getMimeType(),row.getSizeBytes(),row.getWidth(),row.getHeight(),row.getDurationMs(),row.getRotationDegrees(),path);
    }
    private Upload dto(StoryUpload row) {
        boolean valid=row.getExpiresAt()==null || row.getExpiresAt().isAfter(clock.now());
        return new Upload(row.getId(),row.getMediaType(),valid?row.getUploadStatus():"EXPIRED",row.getExpiresAt(),valid?media(row,null):null);
    }
    static ConflictException conflict() { return new ConflictException("Yêu cầu tin xung đột, đã hết hạn hoặc đã được sử dụng."); }
}
