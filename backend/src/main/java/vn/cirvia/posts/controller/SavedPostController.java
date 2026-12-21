package vn.cirvia.posts.controller;

import org.springframework.data.domain.Page;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.posts.dto.BookmarkStateDto;
import vn.cirvia.posts.service.*;
import vn.cirvia.users.dto.PublicPostResponseDto;

@RestController
@RequestMapping("/api/v1/posts")
public class SavedPostController {
    private final SavedPostService saves;
    private final PostService posts;
    public SavedPostController(SavedPostService saves, PostService posts) { this.saves = saves; this.posts = posts; }
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ErrorResponse> invalidParameter(MethodArgumentTypeMismatchException ex) {
        return ResponseEntity.badRequest().body(new ErrorResponse("BAD_REQUEST",
                "Mã bài viết, trang và kích thước trang phải là số nguyên hợp lệ."));
    }
    @PostMapping("/{postId}/save")
    public ResponseEntity<BookmarkStateDto> save(@PathVariable Long postId, @AuthenticationPrincipal UserPrincipal viewer) {
        if (viewer == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(saves.setSaved(viewer.getId(), postId, true));
    }
    @DeleteMapping("/{postId}/save")
    public ResponseEntity<BookmarkStateDto> unsave(@PathVariable Long postId, @AuthenticationPrincipal UserPrincipal viewer) {
        if (viewer == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(saves.setSaved(viewer.getId(), postId, false));
    }
    @GetMapping("/saved")
    public ResponseEntity<Page<PublicPostResponseDto>> saved(@RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size, @AuthenticationPrincipal UserPrincipal viewer) {
        if (viewer == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(posts.getSavedPosts(viewer.getId(), page, size).map(PublicPostResponseDto::from));
    }
}
