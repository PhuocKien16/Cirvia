package vn.cirvia.blocking.controller;

import org.springframework.dao.*;
import org.springframework.data.domain.Page;
import org.springframework.http.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import vn.cirvia.blocking.dto.BlockedUserDto;
import vn.cirvia.blocking.service.UserBlockService;
import vn.cirvia.common.dto.ErrorResponse;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.friends.dto.RelationshipDto;

@RestController
@RequestMapping("/api/v1/users")
public class UserBlockController {
    private final UserBlockService service;
    public UserBlockController(UserBlockService service) { this.service = service; }
    @PostMapping("/{userId}/block")
    public ResponseEntity<RelationshipDto> block(@PathVariable Long userId, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.block(principal.getId(), userId));
    }
    @DeleteMapping("/{userId}/block")
    public ResponseEntity<Void> unblock(@PathVariable Long userId, @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        service.unblock(principal.getId(), userId);
        return ResponseEntity.noContent().build();
    }
    @GetMapping("/me/blocked")
    public ResponseEntity<Page<BlockedUserDto>> list(@AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        return ResponseEntity.ok(service.list(principal.getId(), page, size));
    }
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ErrorResponse> invalidParameter(Exception ex) {
        return ResponseEntity.badRequest().body(new ErrorResponse("BAD_REQUEST", "Mã tài khoản hoặc phân trang không hợp lệ."));
    }
    @ExceptionHandler({PessimisticLockingFailureException.class, OptimisticLockingFailureException.class})
    public ResponseEntity<ErrorResponse> concurrentUpdate(Exception ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorResponse("CONFLICT", "Quan hệ tài khoản đang thay đổi. Vui lòng làm mới và thử lại."));
    }
}
