package vn.cirvia.auth.password;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import vn.cirvia.common.security.UserPrincipal;

@RestController
@RequestMapping("/api/v1/auth/password")
public class PasswordRecoveryController {
    private final PasswordRecoveryService service;
    public PasswordRecoveryController(PasswordRecoveryService service) { this.service = service; }

    @PostMapping("/forgot")
    public ResponseEntity<PasswordRecoveryReceipt> request(@Valid @RequestBody PasswordRequests.Forgot body, HttpServletRequest http) {
        return ResponseEntity.accepted().body(service.request(body.email(), http.getRemoteAddr()));
    }
    @PostMapping("/forgot/resend")
    public ResponseEntity<PasswordRecoveryReceipt> resend(@Valid @RequestBody PasswordRequests.Resend body, HttpServletRequest http) {
        return ResponseEntity.accepted().body(service.resend(body.requestId(), http.getRemoteAddr()));
    }
    @PostMapping("/forgot/verify")
    public PasswordResetGrant verify(@Valid @RequestBody PasswordRequests.Verify body) {
        return service.verify(body.requestId(), body.otp());
    }
    @PostMapping("/reset")
    public ResponseEntity<Void> reset(@Valid @RequestBody PasswordRequests.Reset body) {
        service.reset(body.resetToken(), body.newPassword());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/change")
    public ResponseEntity<Void> change(@AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody PasswordRequests.Change body) {
        service.change(principal.getId(), body.currentPassword(), body.newPassword());
        return ResponseEntity.noContent().build();
    }
}
