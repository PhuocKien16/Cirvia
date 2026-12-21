package vn.cirvia.posts.entity;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "post_media", uniqueConstraints = @UniqueConstraint(columnNames = {"post_id", "sort_order"}))
public class PostMedia {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY) private Long id;
    @Column(name = "post_id", nullable = false) private Long postId;
    @Column(name = "upload_id") private Long uploadId;
    @Column(name = "media_type", nullable = false, length = 16) private String mediaType = "IMAGE";
    @Column(nullable = false, length = 500) private String url;
    @Column(name = "sort_order", nullable = false) private int sortOrder;
    @Column(name = "created_at", nullable = false, updatable = false) private Instant createdAt;
    protected PostMedia() {}
    public PostMedia(Long postId, Long uploadId, String url, int sortOrder) {
        this.postId = postId; this.uploadId = uploadId; this.url = url;
        this.sortOrder = sortOrder; this.createdAt = Instant.now();
    }
    public Long getId() { return id; }
    public Long getPostId() { return postId; }
    public String getUrl() { return url; }
    public int getSortOrder() { return sortOrder; }
    public void setSortOrder(int value) { sortOrder = value; }
}
