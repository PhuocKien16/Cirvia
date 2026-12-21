package vn.cirvia.friends.controller;

import jakarta.validation.Valid;
import org.springframework.dao.*;
import org.springframework.data.domain.Page;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.friends.dto.*;
import vn.cirvia.friends.entity.FriendshipStatus;
import vn.cirvia.friends.service.FriendRequestService;

@RestController
@RequestMapping("/api/v1/friends")
public class FriendRequestController {
    private final FriendRequestService service;
    public FriendRequestController(FriendRequestService service) { this.service = service; }

    @GetMapping
    public ResponseEntity<FriendsPageDto> friends(@RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.friends(principal.getId(), q, page, size));
    }

    @DeleteMapping("/{friendUserId}")
    public ResponseEntity<RelationshipDto> unfriend(@PathVariable Long friendUserId, @RequestParam Long version,
                                                   @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.unfriend(principal.getId(), friendUserId, version));
    }

    @PostMapping("/requests")
    public ResponseEntity<RelationshipDto> send(@Valid @RequestBody SendFriendRequest request,
                                               @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.status(HttpStatus.CREATED).body(service.send(principal.getId(), request.receiverId()));
    }

    @GetMapping("/relationship/{userId}")
    public ResponseEntity<RelationshipDto> relationship(@PathVariable Long userId,
                                                        @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.getRelationship(principal.getId(), userId));
    }

    @GetMapping("/requests/incoming")
    public ResponseEntity<Page<FriendRequestDto>> incoming(@RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.pending(principal.getId(), true, page, size));
    }

    @GetMapping("/requests/outgoing")
    public ResponseEntity<Page<FriendRequestDto>> outgoing(@RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.pending(principal.getId(), false, page, size));
    }

    @PostMapping("/requests/{id}/accept")
    public ResponseEntity<RelationshipDto> accept(@PathVariable Long id, @Valid @RequestBody RespondFriendRequest request,
                                                 @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.respond(principal.getId(), id, request.version(), FriendshipStatus.ACCEPTED));
    }

    @GetMapping("/requests/{id}")
    public ResponseEntity<FriendRequestDto> incomingRequest(@PathVariable Long id,
                                                 @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.incomingRequest(principal.getId(), id));
    }

    @PostMapping("/requests/{id}/reject")
    public ResponseEntity<RelationshipDto> reject(@PathVariable Long id, @Valid @RequestBody RespondFriendRequest request,
                                                 @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.respond(principal.getId(), id, request.version(), FriendshipStatus.REJECTED));
    }

    @DeleteMapping("/requests/{id}")
    public ResponseEntity<RelationshipDto> cancel(@PathVariable Long id, @RequestParam Long version,
                                                 @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.respond(principal.getId(), id, version, FriendshipStatus.CANCELED));
    }

    @ExceptionHandler({MethodArgumentTypeMismatchException.class, MissingServletRequestParameterException.class})
    public ResponseEntity<ErrorResponse> invalidParameter(Exception ex) {
        return ResponseEntity.badRequest().body(new ErrorResponse("BAD_REQUEST", "Tham số lời mời hoặc phân trang không hợp lệ."));
    }

    @ExceptionHandler({PessimisticLockingFailureException.class, OptimisticLockingFailureException.class})
    public ResponseEntity<ErrorResponse> concurrentUpdate(Exception ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorResponse("CONFLICT", "Lời mời đang thay đổi. Vui lòng làm mới và thử lại."));
    }
}
