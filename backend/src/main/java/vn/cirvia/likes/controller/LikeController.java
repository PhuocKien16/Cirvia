package vn.cirvia.likes.controller;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.likes.service.LikeService;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/posts/{postId}/like")
public class LikeController {

    private final LikeService likeService;

    public LikeController(LikeService likeService) {
        this.likeService = likeService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> likePost(
            @PathVariable Long postId,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        likeService.likePost(userPrincipal.getId(), postId);
        long count = likeService.getLikeCount(postId);
        return ResponseEntity.ok(Map.of("liked", true, "likeCount", count));
    }

    @DeleteMapping
    public ResponseEntity<Map<String, Object>> unlikePost(
            @PathVariable Long postId,
            @AuthenticationPrincipal UserPrincipal userPrincipal) {

        if (userPrincipal == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        likeService.unlikePost(userPrincipal.getId(), postId);
        long count = likeService.getLikeCount(postId);
        return ResponseEntity.ok(Map.of("liked", false, "likeCount", count));
    }
}

