package vn.cirvia.likes.controller;

import jakarta.validation.Valid;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.likes.dto.*;
import vn.cirvia.likes.service.ReactionService;

@RestController @RequestMapping("/api/v1/posts/{postId}")
public class ReactionController {
    private final ReactionService service;
    public ReactionController(ReactionService service) { this.service=service; }
    private <T> ResponseEntity<T> response(T value) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate()).body(value);
    }
    @GetMapping("/reactions")
    public ResponseEntity<ReactionSummaryDto> postSummary(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId) {
        return response(service.summary(actor.getId(),postId,null));
    }
    @GetMapping("/reactions/users")
    public ResponseEntity<ReactorPageDto> postReactors(@AuthenticationPrincipal UserPrincipal actor,
            @PathVariable long postId, @RequestParam(required=false) vn.cirvia.likes.ReactionType type,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        return response(service.reactors(actor.getId(), postId, null, type, page, size));
    }
    @PutMapping("/reaction")
    public ResponseEntity<ReactionSummaryDto> setPost(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId,@Valid @RequestBody SetReactionRequest request) {
        return response(service.set(actor.getId(),postId,null,request.type()));
    }
    @DeleteMapping("/reaction")
    public ResponseEntity<ReactionSummaryDto> removePost(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId) {
        return response(service.set(actor.getId(),postId,null,null));
    }
    @GetMapping("/comments/{commentId}/reactions")
    public ResponseEntity<ReactionSummaryDto> commentSummary(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId,@PathVariable long commentId) {
        return response(service.summary(actor.getId(),postId,commentId));
    }
    @GetMapping("/comments/{commentId}/reactions/users")
    public ResponseEntity<ReactorPageDto> commentReactors(@AuthenticationPrincipal UserPrincipal actor,
            @PathVariable long postId, @PathVariable long commentId,
            @RequestParam(required=false) vn.cirvia.likes.ReactionType type,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        return response(service.reactors(actor.getId(), postId, commentId, type, page, size));
    }
    @PutMapping("/comments/{commentId}/reaction")
    public ResponseEntity<ReactionSummaryDto> setComment(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId,@PathVariable long commentId,@Valid @RequestBody SetReactionRequest request) {
        return response(service.set(actor.getId(),postId,commentId,request.type()));
    }
    @DeleteMapping("/comments/{commentId}/reaction")
    public ResponseEntity<ReactionSummaryDto> removeComment(@AuthenticationPrincipal UserPrincipal actor,@PathVariable long postId,@PathVariable long commentId) {
        return response(service.set(actor.getId(),postId,commentId,null));
    }
}
