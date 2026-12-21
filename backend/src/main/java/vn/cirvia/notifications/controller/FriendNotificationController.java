package vn.cirvia.notifications.controller;

import java.util.Map;
import org.springframework.data.domain.Page;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.common.dto.ErrorResponse;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import vn.cirvia.notifications.dto.FriendNotificationDto;
import vn.cirvia.notifications.service.FriendNotificationService;

@RestController
@RequestMapping("/api/v1/friends/notifications")
public class FriendNotificationController {
    private final FriendNotificationService service;
    public FriendNotificationController(FriendNotificationService service) { this.service = service; }
    @GetMapping
    public ResponseEntity<Page<FriendNotificationDto>> inbox(@AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.inbox(principal.getId(), page, size));
    }
    @GetMapping("/unread-count")
    public ResponseEntity<Map<String, Long>> unread(@AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(Map.of("unreadCount", service.unreadCount(principal.getId())));
    }
    @PostMapping("/{id}/read")
    public ResponseEntity<Void> read(@PathVariable Long id, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        service.markRead(principal.getId(), id);
        return ResponseEntity.noContent().build();
    }
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ErrorResponse> invalidParameter(Exception ex) {
        return ResponseEntity.badRequest().body(new ErrorResponse("BAD_REQUEST", "Tham số thông báo không hợp lệ."));
    }
}
