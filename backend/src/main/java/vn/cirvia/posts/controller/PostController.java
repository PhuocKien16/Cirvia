package vn.cirvia.posts.controller;

import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.dto.PostResponseDto;
import vn.cirvia.posts.dto.UpdatePostRequest;
import vn.cirvia.posts.service.PostService;

@RestController
@RequestMapping("/api/v1/posts")
public class PostController {

    private final PostService postService;

    public PostController(PostService postService) {
        this.postService = postService;
    }

    @GetMapping
    public ResponseEntity<Page<PostResponseDto>> getFeed(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        Long currentUserId = userPrincipal != null ? userPrincipal.getId() : null;
        if (page < 0 || size < 1 || size > 100) {
            throw new vn.cirvia.common.exception.BadRequestException("Trang phải từ 0; số bài mỗi trang từ 1 đến 100.");
        }
        PageRequest pageRequest = PageRequest.of(page, size, Sort.by("createdAt", "id").descending());
        Page<PostResponseDto> feed = postService.getFeed(currentUserId, pageRequest);
        return ResponseEntity.ok(feed);
    }

    @GetMapping("/{id}")
    public ResponseEntity<PostResponseDto> getPostById(
            @PathVariable Long id,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        Long currentUserId = userPrincipal != null ? userPrincipal.getId() : null;
        PostResponseDto post = postService.getPostById(id, currentUserId);
        return ResponseEntity.ok(post);
    }

    @PostMapping
    public ResponseEntity<PostResponseDto> createPost(
            @Valid @RequestBody CreatePostRequest request,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        PostResponseDto created = postService.createPost(userPrincipal.getId(), request);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @RequestMapping(value = "/{id}", method = {RequestMethod.PATCH, RequestMethod.PUT})
    public ResponseEntity<PostResponseDto> updatePost(
            @PathVariable Long id,
            @Valid @RequestBody UpdatePostRequest request,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        PostResponseDto updated = postService.updatePost(id, userPrincipal.getId(), request);
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deletePost(
            @PathVariable Long id,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        postService.deletePost(id, userPrincipal.getId());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me")
    public ResponseEntity<Page<PostResponseDto>> getMyPosts(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        if (page < 0 || size < 1 || size > 100) {
            throw new vn.cirvia.common.exception.BadRequestException("Trang phải từ 0; số bài mỗi trang từ 1 đến 100.");
        }
        PageRequest pageRequest = PageRequest.of(page, size, Sort.by("createdAt", "id").descending());
        Page<PostResponseDto> myPosts = postService.getOwnPosts(userPrincipal.getId(), pageRequest);
        return ResponseEntity.ok(myPosts);
    }
}
