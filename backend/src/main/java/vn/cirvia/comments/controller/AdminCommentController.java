package vn.cirvia.comments.controller;

import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.comments.dto.AdminCommentDto;
import vn.cirvia.comments.service.AdminCommentService;

@RestController
@RequestMapping("/api/v1/admin")
public class AdminCommentController {
    private final AdminCommentService comments;
    public AdminCommentController(AdminCommentService comments) { this.comments = comments; }
    @GetMapping("/comments")
    public Page<AdminCommentDto> list(@RequestParam(defaultValue = "0") String page,
            @RequestParam(defaultValue = "10") String size, @RequestParam(required = false) String q,
            @RequestParam(required = false) String visibility, @RequestParam(required = false) String postId) {
        return comments.list(page, size, q, visibility, postId);
    }
    @DeleteMapping("/posts/{postId}/comments/{commentId}")
    public ResponseEntity<Void> delete(@PathVariable String postId, @PathVariable String commentId) {
        comments.delete(postId, commentId);
        return ResponseEntity.noContent().build();
    }
}
