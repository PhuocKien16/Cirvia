package vn.cirvia.posts.controller;

import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.posts.dto.PostResponseDto;
import vn.cirvia.posts.service.AdminPostService;

@RestController
@RequestMapping("/api/v1/admin/posts")
public class AdminPostController {
    private final AdminPostService posts;
    public AdminPostController(AdminPostService posts) { this.posts = posts; }
    @GetMapping
    public Page<PostResponseDto> list(@RequestParam(defaultValue = "0") String page,
            @RequestParam(defaultValue = "10") String size, @RequestParam(required = false) String q,
            @RequestParam(required = false) String visibility, @AuthenticationPrincipal UserPrincipal principal) {
        return posts.list(page, size, q, visibility, principal.getId());
    }
    @GetMapping("/{id}")
    public PostResponseDto detail(@PathVariable String id, @AuthenticationPrincipal UserPrincipal principal) {
        return posts.detail(id, principal.getId());
    }
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(@PathVariable String id, @AuthenticationPrincipal UserPrincipal principal) {
        posts.delete(id, principal != null ? principal.getId() : null);
        return ResponseEntity.noContent().build();
    }
}
