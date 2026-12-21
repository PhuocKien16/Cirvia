package vn.cirvia.stories.controller;

import java.io.IOException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.core.io.Resource;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.chat.dto.ChatDtos.*;
import vn.cirvia.chat.service.ChatService;
import vn.cirvia.stories.dto.StoryDtos.*;
import vn.cirvia.stories.service.*;

@RestController @RequestMapping("/api/v1/stories")
public class StoryController {
    private final StoryService stories;
    private final StoryMediaService media;
    private final ChatService chat;
    public StoryController(StoryService stories,StoryMediaService media,ChatService chat) { this.stories=stories; this.media=media; this.chat=chat; }
    private <T> ResponseEntity<T> result(Result<T> result) {
        return ResponseEntity.status(result.created()?201:200).cacheControl(CacheControl.noStore().cachePrivate()).body(result.value());
    }
    @PostMapping("/uploads")
    public ResponseEntity<Upload> init(@AuthenticationPrincipal UserPrincipal actor,@Valid @RequestBody vn.cirvia.stories.dto.StoryDtos.InitRequest input) {
        return result(media.init(actor.getId(),input));
    }
    @PutMapping("/uploads/{id}/content")
    public Upload upload(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id,
                          @RequestHeader(value=HttpHeaders.CONTENT_TYPE,required=false) String mime,
                          @RequestHeader(value=HttpHeaders.CONTENT_LENGTH,required=false) Long length,
                          @RequestHeader(value="X-Content-SHA256",required=false) String sha,HttpServletRequest request) throws IOException {
        return media.upload(actor.getId(),id,mime,length,sha,request.getInputStream());
    }
    @GetMapping("/uploads/{id}")
    public ResponseEntity<Upload> upload(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id) { return privateBody(media.metadata(actor.getId(),id)); }
    @PostMapping
    public ResponseEntity<Detail> publish(@AuthenticationPrincipal UserPrincipal actor,@Valid @RequestBody PublishRequest input) { return result(stories.publish(actor.getId(),input)); }
    @GetMapping("/feed")
    public ResponseEntity<Feed> feed(@AuthenticationPrincipal UserPrincipal actor,@RequestParam(required=false) String cursor,@RequestParam(defaultValue="20") int limit) {
        return privateBody(stories.feed(actor.getId(),cursor,limit));
    }
    @GetMapping("/{id}")
    public ResponseEntity<Detail> detail(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id) { return privateBody(stories.detail(actor.getId(),id)); }
    @PostMapping("/{id}/views")
    public ResponseEntity<Void> viewed(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id) { stories.viewed(actor.getId(),id); return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build(); }
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id) { stories.delete(actor.getId(),id); return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build(); }
    @PostMapping("/{id}/replies")
    public ResponseEntity<MessageDto> reply(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id,@Valid @RequestBody ReplyRequest input) {
        return result(chat.replyStory(actor.getId(),id,input.clientMessageId(),input.body()));
    }
    @RequestMapping(path="/{id}/content",method={RequestMethod.GET,RequestMethod.HEAD})
    public ResponseEntity<Resource> content(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long id) {
        var content=media.content(actor.getId(),id); var metadata=content.media();
        String extension=switch(metadata.mimeType()) { case "image/jpeg" -> "jpg"; case "image/png" -> "png"; case "image/webp" -> "webp"; default -> "mp4"; };
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(metadata.mimeType())).contentLength(metadata.sizeBytes())
                .cacheControl(CacheControl.noStore().cachePrivate()).header("X-Content-Type-Options","nosniff")
                .header(HttpHeaders.CONTENT_DISPOSITION,"inline; filename=\"story-"+id+"."+extension+"\"").body(content.resource());
    }
    private <T> ResponseEntity<T> privateBody(T value) { return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate()).header("X-Content-Type-Options","nosniff").body(value); }
}
