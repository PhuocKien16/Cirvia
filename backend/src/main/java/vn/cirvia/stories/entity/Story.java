package vn.cirvia.stories.entity;

import jakarta.persistence.*;
import java.time.Instant;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;

@Entity
@Table(name="stories")
public class Story {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY)
    private Long id;
    private Long authorId;
    private Long uploadId;
    @Column(columnDefinition="char(36)")
    private String clientStoryId;
    @Column(columnDefinition="TEXT")
    private String caption;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant createdAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant expiresAt;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant deletedAt;

    public Long getId() { return id; }
    public void setId(Long value) { id=value; }
    public Long getAuthorId() { return authorId; }
    public void setAuthorId(Long value) { authorId=value; }
    public Long getUploadId() { return uploadId; }
    public void setUploadId(Long value) { uploadId=value; }
    public String getClientStoryId() { return clientStoryId; }
    public void setClientStoryId(String value) { clientStoryId=value; }
    public String getCaption() { return caption; }
    public void setCaption(String value) { caption=value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { createdAt=value; }
    public Instant getExpiresAt() { return expiresAt; }
    public void setExpiresAt(Instant value) { expiresAt=value; }
    public Instant getDeletedAt() { return deletedAt; }
    public void setDeletedAt(Instant value) { deletedAt=value; }
}
