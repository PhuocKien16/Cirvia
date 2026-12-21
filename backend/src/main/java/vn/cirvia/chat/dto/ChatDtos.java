package vn.cirvia.chat.dto;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.*;
import java.time.Instant;
import java.util.List;
import vn.cirvia.common.exception.BadRequestException;

public final class ChatDtos {
    private ChatDtos() {}
    public interface StrictRequest {
        @JsonAnySetter default void unknown(String field, Object ignored) {
            throw new BadRequestException("Trường yêu cầu Chat không được hỗ trợ.");
        }
    }
    public record StartRequest(@NotNull @Positive Long recipientId) implements StrictRequest {}
    public record SendRequest(@NotBlank String clientMessageId, @NotBlank String type,
                              String body, @Positive Long attachmentId, @Positive Long sharedPostId) implements StrictRequest {
        public SendRequest(String clientMessageId, String type, String body, Long attachmentId) {
            this(clientMessageId,type,body,attachmentId,null);
        }
        @Override public String toString() { return "SendRequest[redacted]"; }
    }
    public record ReadRequest(@NotNull @Positive Long lastReadMessageId) implements StrictRequest {}
    public record InitRequest(@NotBlank String clientUploadId, @NotBlank String type,
                              @NotBlank String mimeType, @Positive long sizeBytes) implements StrictRequest {}
    public record PeerDto(long id, boolean available, String displayName, String avatarId) {}
    public record AttachmentDto(long id, String type, String mimeType, long sizeBytes,
                                Integer width, Integer height, Long durationMs, Integer rotationDegrees, String contentPath) {}
    public record UploadDto(long id, long conversationId, String type, String status,
                            Instant expiresAt, AttachmentDto attachment) {}
    public record MessageDto(long id, long conversationId, long sequence, long senderId,
                             String clientMessageId, String type, String body, AttachmentDto attachment,
                             Long sharedPostId, Long storyId, Instant createdAt, boolean readByRecipient) {
        public MessageDto(long id,long conversationId,long sequence,long senderId,String clientMessageId,String type,String body,
                          AttachmentDto attachment,Long sharedPostId,Instant createdAt,boolean readByRecipient) {
            this(id,conversationId,sequence,senderId,clientMessageId,type,body,attachment,sharedPostId,null,createdAt,readByRecipient);
        }
        @Override public String toString() { return "MessageDto[id=" + id + ", redacted]"; }
    }
    public record ConversationDto(long id, PeerDto peer, Instant createdAt, Instant lastActivityAt,
                                  MessageDto lastMessage, long unreadCount, boolean canSend,
                                  long myLastReadSequence, long peerLastReadSequence) {}
    public record ConversationPage(List<ConversationDto> content, int number, int size, long totalElements, int totalPages) {}
    public record MessageSlice(List<MessageDto> content, int limit, boolean hasMore, Long nextBeforeSequence) {}
    public record SharedPostDto(long messageId, long postId, boolean available, String authorDisplayName,
                                String textExcerpt, String thumbnailUrl) {
        @Override public String toString() { return "SharedPostDto[redacted]"; }
    }
    public record ReadStateDto(long conversationId, Long lastReadMessageId, long lastReadSequence,
                               Instant lastReadAt, long unreadCount) {}
    public record Result<T>(T value, boolean created) {}
}
