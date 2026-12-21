package vn.cirvia.chat.controller;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.*;
import org.springframework.core.io.Resource;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.chat.dto.ChatDtos.*;
import vn.cirvia.chat.service.*;
import vn.cirvia.common.security.UserPrincipal;
import java.io.IOException;

@RestController
@RequestMapping("/api/v1/conversations")
public class ChatController {
    private final ChatService chat;
    private final ChatMediaService media;
    public ChatController(ChatService chat, ChatMediaService media) { this.chat=chat; this.media=media; }
    private <T> ResponseEntity<T> result(Result<T> result) {
        return ResponseEntity.status(result.created()?201:200).cacheControl(CacheControl.noStore()).body(result.value());
    }
    @PostMapping
    public ResponseEntity<ConversationDto> start(@AuthenticationPrincipal UserPrincipal actor, @Valid @RequestBody StartRequest request) {
        return result(chat.start(actor.getId(),request.recipientId()));
    }
    @GetMapping
    public ConversationPage inbox(@AuthenticationPrincipal UserPrincipal actor, @RequestParam(defaultValue="0") int page,
                                  @RequestParam(defaultValue="20") int size) { return chat.inbox(actor.getId(),page,size); }
    @GetMapping("/{id}")
    public ConversationDto detail(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id) { return chat.detail(actor.getId(),id); }
    @GetMapping("/{id}/messages")
    public MessageSlice history(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id,
                                @RequestParam(required=false) Long beforeSequence, @RequestParam(defaultValue="20") int limit) {
        return chat.history(actor.getId(),id,beforeSequence,limit);
    }
    @PostMapping("/{id}/messages")
    public ResponseEntity<MessageDto> send(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @Valid @RequestBody SendRequest request) {
        return result(chat.send(actor.getId(),id,request));
    }
    @GetMapping("/{id}/shared-posts")
    public ResponseEntity<java.util.List<SharedPostDto>> sharedPosts(@AuthenticationPrincipal UserPrincipal actor,
            @PathVariable long id, @RequestParam java.util.List<Long> messageIds) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate())
                .header("X-Content-Type-Options","nosniff").body(chat.sharedPosts(actor.getId(),id,messageIds));
    }
    @PatchMapping("/{id}/read")
    public ReadStateDto read(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @Valid @RequestBody ReadRequest request) {
        return chat.markRead(actor.getId(),id,request.lastReadMessageId());
    }
    @GetMapping("/{id}/story-replies")
    public ResponseEntity<java.util.List<vn.cirvia.stories.dto.StoryDtos.Preview>> storyReplies(@AuthenticationPrincipal UserPrincipal actor,
            @PathVariable long id,@RequestParam java.util.List<Long> messageIds) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate()).header("X-Content-Type-Options","nosniff")
                .body(chat.storyReplies(actor.getId(),id,messageIds));
    }
    @PostMapping("/{id}/attachments")
    public ResponseEntity<UploadDto> init(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @Valid @RequestBody InitRequest request) {
        return result(media.init(actor.getId(),id,request));
    }
    @PutMapping("/{id}/attachments/{attachmentId}/content")
    public UploadDto upload(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @PathVariable long attachmentId,
                            @RequestHeader(value=HttpHeaders.CONTENT_TYPE,required=false) String mime,
                            @RequestHeader(value=HttpHeaders.CONTENT_LENGTH,required=false) Long length,
                            @RequestHeader(value="X-Content-SHA256",required=false) String sha, HttpServletRequest request) throws IOException {
        return media.upload(actor.getId(),id,attachmentId,mime,length,sha,request.getInputStream());
    }
    @GetMapping("/{id}/attachments/{attachmentId}")
    public UploadDto metadata(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @PathVariable long attachmentId) {
        return media.metadata(actor.getId(),id,attachmentId);
    }
    @RequestMapping(path="/{id}/attachments/{attachmentId}/content",method={RequestMethod.GET,RequestMethod.HEAD})
    public ResponseEntity<Resource> content(@AuthenticationPrincipal UserPrincipal actor, @PathVariable long id, @PathVariable long attachmentId) {
        var file=media.content(actor.getId(),id,attachmentId); var metadata=file.metadata();
        String extension=switch(metadata.mimeType()) { case "image/jpeg" -> "jpg"; case "image/png" -> "png"; case "image/webp" -> "webp"; case "audio/mp4" -> "m4a"; default -> "mp4"; };
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(metadata.mimeType())).contentLength(metadata.sizeBytes())
                .cacheControl(CacheControl.noStore().cachePrivate()).header("X-Content-Type-Options","nosniff")
                .header(HttpHeaders.CONTENT_DISPOSITION,"inline; filename=\"chat-"+metadata.id()+"."+extension+"\"").body(file.resource());
    }
}
