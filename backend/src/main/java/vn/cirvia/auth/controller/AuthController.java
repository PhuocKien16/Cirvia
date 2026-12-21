package vn.cirvia.auth.controller;

import jakarta.validation.Valid;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import vn.cirvia.auth.dto.AuthResponse;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.auth.service.AuthService;
import vn.cirvia.auth.registration.*;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.users.dto.UserDto;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;
    private final RegistrationService registrationService;

    public AuthController(AuthService authService, RegistrationService registrationService) {
        this.authService = authService;
        this.registrationService = registrationService;
    }

    @PostMapping("/register")
    public ResponseEntity<RegistrationReceipt> register(@Valid @RequestBody RegisterRequest request, HttpServletRequest http) {
        return ResponseEntity.status(HttpStatus.ACCEPTED).body(registrationService.register(request, http.getRemoteAddr()));
    }

    @PostMapping("/register/verify")
    public UserDto verify(@Valid @RequestBody VerifyRegistrationRequest request) {
        return registrationService.verify(request.registrationId(), request.otp());
    }

    @PostMapping("/register/resend-otp")
    public RegistrationReceipt resend(@Valid @RequestBody ResendRegistrationRequest request, HttpServletRequest http) {
        return registrationService.resend(request.registrationId(), http.getRemoteAddr());
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        AuthResponse response = authService.login(request);
        return ResponseEntity.ok(response);
    }

    @GetMapping("/me")
    public ResponseEntity<UserDto> getCurrentUser(@AuthenticationPrincipal UserPrincipal userPrincipal) {
        UserDto userDto = authService.getCurrentUser(userPrincipal);
        return ResponseEntity.ok(userDto);
    }

    @PostMapping("/logout")
    public ResponseEntity<Void> logout(@RequestHeader(value = "Authorization", required = false) String bearerToken) {
        authService.logout(bearerToken);
        return ResponseEntity.noContent().build();
    }
}
