package vn.cirvia.auth.service;

import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.dto.AuthResponse;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.auth.entity.UserSession;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.security.JwtTokenProvider;
import vn.cirvia.common.security.TokenHashUtil;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.users.dto.UserDto;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

import java.time.Instant;
import java.util.UUID;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final UserSessionRepository sessionRepository;
    private final PasswordEncoder passwordEncoder;
    private final AuthenticationManager authenticationManager;
    private final JwtTokenProvider tokenProvider;

    public AuthService(UserRepository userRepository,
                       UserSessionRepository sessionRepository,
                       PasswordEncoder passwordEncoder,
                       AuthenticationManager authenticationManager,
                       JwtTokenProvider tokenProvider) {
        this.userRepository = userRepository;
        this.sessionRepository = sessionRepository;
        this.passwordEncoder = passwordEncoder;
        this.authenticationManager = authenticationManager;
        this.tokenProvider = tokenProvider;
    }

    @Transactional
    public UserDto register(RegisterRequest request) {
        String normalizedEmail = request.getEmail();
        if (userRepository.existsByEmail(normalizedEmail)) {
            throw new BadRequestException("Email is already registered: " + normalizedEmail);
        }

        String passwordHash = passwordEncoder.encode(request.getPassword());
        User user = new User(
                normalizedEmail,
                passwordHash,
                request.getDisplayName(),
                UserRole.USER
        );

        User savedUser = userRepository.save(user);
        return UserDto.fromEntity(savedUser);
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String normalizedEmail = request.getEmail();
        Authentication authentication = authenticationManager.authenticate(
                new UsernamePasswordAuthenticationToken(
                        normalizedEmail,
                        request.getPassword()
                )
        );

        UserPrincipal userPrincipal = (UserPrincipal) authentication.getPrincipal();
        User user = userRepository.findById(userPrincipal.getId())
                .orElseThrow(() -> new BadRequestException("User record not found"));

        if (user.getStatus() != UserStatus.ACTIVE) {
            throw new BadRequestException("Account is currently suspended: " + user.getStatus());
        }

        String token = tokenProvider.generateToken(authentication);
        Instant expiresAt = tokenProvider.getExpirationInstant(token);
        String tokenHash = TokenHashUtil.hashToken(token);

        UserSession session = new UserSession(
                UUID.randomUUID().toString(),
                user,
                tokenHash,
                expiresAt
        );
        sessionRepository.save(session);

        return new AuthResponse(token, UserDto.fromEntity(user));
    }

    @Transactional
    public void logout(String bearerToken) {
        if (bearerToken != null && bearerToken.startsWith("Bearer ")) {
            String rawToken = bearerToken.substring(7);
            String tokenHash = TokenHashUtil.hashToken(rawToken);
            sessionRepository.revokeByTokenHash(tokenHash, Instant.now());
        }
    }

    @Transactional(readOnly = true)
    public UserDto getCurrentUser(UserPrincipal userPrincipal) {
        if (userPrincipal == null) {
            throw new BadRequestException("Not authenticated");
        }
        User user = userRepository.findById(userPrincipal.getId())
                .orElseThrow(() -> new BadRequestException("User record not found"));

        if (user.getStatus() != UserStatus.ACTIVE) {
            throw new BadRequestException("Account is currently suspended");
        }
        return UserDto.fromEntity(user);
    }
}
