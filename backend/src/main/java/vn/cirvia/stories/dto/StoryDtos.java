package vn.cirvia.stories.dto;

import java.time.Instant;
import java.util.List;
import jakarta.validation.constraints.*;
import vn.cirvia.chat.dto.ChatDtos.StrictRequest;

public final class StoryDtos {
    private StoryDtos() {}
    public record InitRequest(@NotBlank String clientUploadId,@NotBlank String type,@NotBlank String mimeType,@Positive long sizeBytes) implements StrictRequest {}
    public record PublishRequest(@NotBlank String clientStoryId,@NotNull @Positive Long uploadId,String caption) implements StrictRequest {
        @Override public String toString() { return "PublishRequest[redacted]"; }
    }
    public record ReplyRequest(@NotBlank String clientMessageId,@NotBlank String body) implements StrictRequest {
        @Override public String toString() { return "ReplyRequest[redacted]"; }
    }
    public record Author(long userId,String displayName,String avatarUrl) {}
    public record Media(String type,String mimeType,long sizeBytes,int width,int height,Long durationMs,Integer rotationDegrees,String contentPath) {}
    public record Upload(long id,String type,String status,Instant expiresAt,Media media) {}
    public record Detail(long id,Author author,String caption,Instant createdAt,Instant expiresAt,Instant serverNow,boolean seen,Long seenCount,Media media) {
        @Override public String toString() { return "StoryDetail[id="+id+", redacted]"; }
    }
    public record Ref(long id,Instant createdAt,Instant expiresAt,boolean seen) {}
    public record Group(Author author,List<Ref> stories) {}
    public record Feed(Instant serverNow,Group own,List<Group> items,String nextCursor) {}
    public record Preview(long messageId,Long storyId,boolean available,Detail story) {
        @Override public String toString() { return "StoryPreview[redacted]"; }
    }
}
