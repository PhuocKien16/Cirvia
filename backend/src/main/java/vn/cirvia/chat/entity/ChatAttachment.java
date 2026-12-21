package vn.cirvia.chat.entity;

import jakarta.persistence.*;
import java.time.Instant;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;

@Entity
@Table(name = "chat_attachments")
public class ChatAttachment {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long conversationId;
    private Long uploaderId;
    @Column(columnDefinition="char(36)")
    private String clientUploadId;
    private String mediaType;
    private String storageKey;
    private String declaredMimeType;
    private long declaredSizeBytes;
    private String mimeType;
    private Long sizeBytes;
    @Column(columnDefinition="char(64)")
    private String sha256;
    private Integer width;
    private Integer height;
    private Long durationMs;
    @Column(columnDefinition="smallint")
    private Integer rotationDegrees;
    private String videoCodec;
    private String audioCodec;
    private String uploadStatus;
    private long uploadVersion;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant uploadLeaseUntil;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant createdAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant updatedAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant expiresAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant attachedAt;

    public Long getId() { return id; }
    public void setId(Long value) { this.id = value; }
    public Long getConversationId() { return conversationId; }
    public void setConversationId(Long value) { this.conversationId = value; }
    public Long getUploaderId() { return uploaderId; }
    public void setUploaderId(Long value) { this.uploaderId = value; }
    public String getClientUploadId() { return clientUploadId; }
    public void setClientUploadId(String value) { this.clientUploadId = value; }
    public String getMediaType() { return mediaType; }
    public void setMediaType(String value) { this.mediaType = value; }
    public String getStorageKey() { return storageKey; }
    public void setStorageKey(String value) { this.storageKey = value; }
    public String getDeclaredMimeType() { return declaredMimeType; }
    public void setDeclaredMimeType(String value) { this.declaredMimeType = value; }
    public long getDeclaredSizeBytes() { return declaredSizeBytes; }
    public void setDeclaredSizeBytes(long value) { this.declaredSizeBytes = value; }
    public String getMimeType() { return mimeType; }
    public void setMimeType(String value) { this.mimeType = value; }
    public Long getSizeBytes() { return sizeBytes; }
    public void setSizeBytes(Long value) { this.sizeBytes = value; }
    public String getSha256() { return sha256; }
    public void setSha256(String value) { this.sha256 = value; }
    public Integer getWidth() { return width; }
    public void setWidth(Integer value) { this.width = value; }
    public Integer getHeight() { return height; }
    public void setHeight(Integer value) { this.height = value; }
    public Long getDurationMs() { return durationMs; }
    public void setDurationMs(Long value) { this.durationMs = value; }
    public Integer getRotationDegrees() { return rotationDegrees; }
    public void setRotationDegrees(Integer value) { this.rotationDegrees = value; }
    public String getVideoCodec() { return videoCodec; }
    public void setVideoCodec(String value) { this.videoCodec = value; }
    public String getAudioCodec() { return audioCodec; }
    public void setAudioCodec(String value) { this.audioCodec = value; }
    public String getUploadStatus() { return uploadStatus; }
    public void setUploadStatus(String value) { this.uploadStatus = value; }
    public long getUploadVersion() { return uploadVersion; }
    public void setUploadVersion(long value) { this.uploadVersion = value; }
    public Instant getUploadLeaseUntil() { return uploadLeaseUntil; }
    public void setUploadLeaseUntil(Instant value) { this.uploadLeaseUntil = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant value) { this.updatedAt = value; }
    public Instant getExpiresAt() { return expiresAt; }
    public void setExpiresAt(Instant value) { this.expiresAt = value; }
    public Instant getAttachedAt() { return attachedAt; }
    public void setAttachedAt(Instant value) { this.attachedAt = value; }

}

