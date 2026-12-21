package vn.cirvia.media.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "media_uploads")
public class MediaUpload {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(name = "owner_id", nullable = false) private Long ownerId;
    @Column(name = "storage_key", nullable = false, length = 100, unique = true) private String storageKey;
    @Column(nullable = false, length = 500, unique = true) private String url;
    @Column(name = "created_at", nullable = false, updatable = false) private Instant createdAt;
    protected MediaUpload() {}
    public MediaUpload(Long ownerId, String storageKey) {
        this.ownerId = ownerId;
        this.storageKey = storageKey;
        this.url = "/uploads/" + storageKey;
        this.createdAt = Instant.now();
    }
    public Long getId() { return id; }
    public Long getOwnerId() { return ownerId; }
    public String getStorageKey() { return storageKey; }
    public String getUrl() { return url; }
}
