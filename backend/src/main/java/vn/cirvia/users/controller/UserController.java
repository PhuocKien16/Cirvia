package vn.cirvia.users.controller;

import jakarta.validation.Valid;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.posts.service.PostService;
import vn.cirvia.users.dto.*;
import vn.cirvia.users.service.UserService;
import vn.cirvia.friends.service.FriendRequestService;
import vn.cirvia.friends.dto.FriendsPageDto;

@RestController
@RequestMapping("/api/v1/users")
public class UserController {
    private final UserService userService;
    private final PostService postService;
    private final FriendRequestService friends;
    public UserController(UserService userService, PostService postService, FriendRequestService friends) {
        this.userService = userService;
        this.postService = postService;
        this.friends = friends;
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ErrorResponse> invalidParameter(MethodArgumentTypeMismatchException ex) {
        return ResponseEntity.badRequest()
                .body(new ErrorResponse("BAD_REQUEST", "Mã người dùng, trang và kích thước trang phải là số nguyên hợp lệ."));
    }

    @PatchMapping("/me")
    public ResponseEntity<UserDto> updateMyProfile(
            @Valid @RequestBody UpdateProfileRequest request,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(userService.updateProfile(principal.getId(), request));
    }

    @GetMapping("/search")
    public ResponseEntity<Page<UserSearchDto>> searchUsers(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(userService.searchUsers(principal.getId(), q, page, size));
    }

    @GetMapping("/{id}")
    public ResponseEntity<PublicUserProfileDto> getPublicProfile(
            @PathVariable Long id, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(userService.getPublicProfile(id, principal.getId()));
    }

    @GetMapping("/{id}/posts")
    public ResponseEntity<Page<PublicPostResponseDto>> getUserPosts(
            @PathVariable Long id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        if (page < 0 || size < 1 || size > 100) {
            throw new BadRequestException("Trang phải từ 0; số bài mỗi trang từ 1 đến 100.");
        }
        userService.getPublicProfile(id, principal.getId());
        var pageable = PageRequest.of(page, size, Sort.by("createdAt", "id").descending());
        return ResponseEntity.ok(postService.getUserPosts(id, principal.getId(), pageable)
                .map(PublicPostResponseDto::from));
    }

    @GetMapping("/{id}/friends")
    public ResponseEntity<FriendsPageDto> getUserFriends(@PathVariable Long id,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(friends.friendsOf(principal.getId(), id, q, page, size));
    }
}
