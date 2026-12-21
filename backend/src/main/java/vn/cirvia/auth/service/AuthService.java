package vn.cirvia.auth.service;

import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.dto.AuthResponse;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.entity.UserSession;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.security.JwtTokenProvider;
import vn.cirvia.common.security.TokenHashUtil;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.users.dto.UserDto;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

import java.time.Instant;
import java.util.UUID;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final UserSessionRepository sessionRepository;
    private final AuthenticationManager authenticationManager;
    private final JwtTokenProvider tokenProvider;
    private final org.springframework.context.ApplicationEventPublisher events;

    public AuthService(UserRepository userRepository,
                       UserSessionRepository sessionRepository,
                       AuthenticationManager authenticationManager,
                       JwtTokenProvider tokenProvider, org.springframework.context.ApplicationEventPublisher events) {
        this.userRepository = userRepository;
        this.sessionRepository = sessionRepository;
        this.authenticationManager = authenticationManager;
        this.tokenProvider = tokenProvider;
        this.events = events;
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String normalizedEmail = request.getEmail();
        // Password mutations take the same lock. Authenticate only after acquiring it,
        // so an old-password login cannot issue an unrevoked session after a reset.
        User lockedUser = userRepository.findLockedByEmail(normalizedEmail).orElse(null);
        Authentication authentication = authenticationManager.authenticate(
                new UsernamePasswordAuthenticationToken(
                        normalizedEmail,
                        request.getPassword()
                )
        );

        UserPrincipal userPrincipal = (UserPrincipal) authentication.getPrincipal();
        User user = lockedUser;
        if (user == null || !user.getId().equals(userPrincipal.getId())) {
            throw new BadRequestException("User record not found");
        }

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
            events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.SessionEnded(tokenHash));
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

    /** Internal operation: caller holds the user row lock in its transaction. */
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void revokeAllUserSessions(Long userId) {
        sessionRepository.revokeAllForUser(userId, Instant.now());
        events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.AllSessionsEnded(userId));
    }
}
