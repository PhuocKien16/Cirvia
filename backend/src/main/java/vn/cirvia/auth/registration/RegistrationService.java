package vn.cirvia.auth.registration;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.users.dto.UserDto;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.repository.UserRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;

@Service
public class RegistrationService {
    private final PendingRegistrationRepository pending;
    private final AuthSendRateLimiter sendLimits;
    private final UserRepository users;
    private final PasswordEncoder passwords;
    private final RegistrationCrypto crypto;
    private final RegistrationMailer mailer;
    private final Clock clock;
    private final RegistrationStorage storage;
    private final boolean enabled;
    private final int emailLimit;
    private final int ipLimit;

    public RegistrationService(PendingRegistrationRepository pending, AuthSendRateLimiter sendLimits,
            UserRepository users, PasswordEncoder passwords, RegistrationCrypto crypto,
            RegistrationMailer mailer, Clock clock, RegistrationStorage storage,
            @Value("${app.registration.enabled:false}") boolean enabled,
            @Value("${app.registration.email-hourly-limit:5}") int emailLimit,
            @Value("${app.registration.ip-hourly-limit:20}") int ipLimit) {
        this.pending = pending; this.sendLimits = sendLimits; this.users = users; this.passwords = passwords;
        this.crypto = crypto; this.mailer = mailer; this.clock = clock; this.storage = storage;
        this.enabled = enabled; this.emailLimit = emailLimit; this.ipLimit = ipLimit;
    }

    private void requireEnabled() {
        if (!enabled) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE, "REGISTRATION_UNAVAILABLE",
                "Đăng ký xác thực email chưa sẵn sàng. Vui lòng thử lại sau.");
        crypto.requireConfigured();
    }

    // Domain errors commit attempt/rate counters. Persistence failures still roll back.
    @Transactional(noRollbackFor = RegistrationException.class)
    public RegistrationReceipt register(RegisterRequest request, String peerIp) {
        requireEnabled();
        Instant now = clock.instant();
        String email = request.getEmail().trim().toLowerCase(Locale.ROOT);
        consumeSendQuota(email, peerIp, now);
        PendingRegistration existing = pending.findEmailLocked(email).orElse(null);
        // Do the same BCrypt work for eligible and duplicate emails as well.
        String candidatePasswordHash = passwords.encode(request.getPassword());
        if (users.existsByEmail(email) || (existing != null && existing.expiresAt.isAfter(now))) {
            // Same public response; only the mailbox owner receives an explanation.
            // Never overwrite an active request's password or disclose its capability.
            mailer.sendExistingAccountNotice(email);
            return receipt(UUID.randomUUID().toString(), email, now, now.plusSeconds(300), now.plusSeconds(60));
        }
        if (existing != null) { pending.delete(existing); pending.flush(); }
        PendingRegistration p = new PendingRegistration();
        p.id = UUID.randomUUID().toString(); p.email = email;
        p.displayName = request.getDisplayName(); p.passwordHash = candidatePasswordHash;
        p.createdAt = now; p.expiresAt = now; p.resendAvailableAt = now;
        p = pending.saveAndFlush(p);
        sendCode(p, now);
        return receipt(p.id, email, now, p.expiresAt, p.resendAvailableAt);
    }

    @Transactional(noRollbackFor = RegistrationException.class)
    public RegistrationReceipt resend(String id, String peerIp) {
        requireEnabled();
        // Lookup only supplies the quota key. Recheck under the row lock below.
        String email = pending.emailForId(id).orElseThrow(this::invalid);
        Instant now = clock.instant();
        consumeSendQuota(email, peerIp, now);
        PendingRegistration p = pending.findLocked(id).orElseThrow(this::invalid);
        if (p.resendAvailableAt.isAfter(now)) {
            long retry = Math.max(1, p.resendAvailableAt.getEpochSecond() - now.getEpochSecond());
            throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS, "OTP_COOLDOWN",
                    "Vui lòng chờ trước khi gửi lại mã.", retry);
        }
        if (users.existsByEmail(p.email)) throw invalid();
        sendCode(p, now);
        return receipt(p.id, p.email, now, p.expiresAt, p.resendAvailableAt);
    }

    private void sendCode(PendingRegistration p, Instant now) {
        String code = crypto.newCode();
        int collisions = 0;
        while (crypto.matches(p.otpHmac, p.id, code)) {
            if (++collisions >= 8) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,
                    "REGISTRATION_UNAVAILABLE", "Chưa thể tạo mã mới. Vui lòng thử lại sau.");
            code = crypto.newCode();
        }
        mailer.sendCode(p.email, code);
        p.otpHmac = crypto.hmac("otp:" + p.id + ":" + code);
        p.expiresAt = now.plusSeconds(300); p.resendAvailableAt = now.plusSeconds(60);
        p.failedAttempts = 0;
    }

    @Transactional(noRollbackFor = RegistrationException.class)
    public UserDto verify(String id, String code) {
        requireEnabled();
        PendingRegistration p = pending.findLocked(id).orElseThrow(this::invalid);
        if (p.failedAttempts >= 5) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS,
                "OTP_ATTEMPTS_EXCEEDED", "Đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.");
        if (p.otpHmac == null || !p.expiresAt.isAfter(clock.instant())) {
            throw new RegistrationException(HttpStatus.BAD_REQUEST, "OTP_EXPIRED",
                    "Mã xác thực đã hết hạn hoặc chưa được gửi. Hãy yêu cầu mã mới.");
        }
        if (!crypto.matches(p.otpHmac, id, code)) {
            p.failedAttempts++;
            if (p.failedAttempts >= 5) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS,
                    "OTP_ATTEMPTS_EXCEEDED", "Đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.");
            throw invalid();
        }
        if (users.existsByEmail(p.email)) throw invalid();
        User user = users.saveAndFlush(new User(p.email, p.passwordHash, p.displayName, UserRole.USER));
        pending.delete(p);
        return UserDto.fromEntity(user);
    }

    private void consumeSendQuota(String email, String ip, Instant now) {
        sendLimits.consume("registration", email, ip, emailLimit, ipLimit, now);
    }

    private RegistrationException invalid() {
        return new RegistrationException(HttpStatus.BAD_REQUEST, "OTP_INVALID",
                "Mã xác thực hoặc yêu cầu không hợp lệ. Vui lòng kiểm tra lại.");
    }

    @Scheduled(fixedDelayString = "${app.registration.cleanup-delay-ms:3600000}",
            initialDelayString = "${app.registration.cleanup-delay-ms:3600000}")
    @Transactional
    public void cleanupExpired() {
        if (!enabled) return;
        // Bounded work, indexed predicates. Never touch users or their sessions.
        storage.deleteExpiredBefore(clock.instant().minusSeconds(86400));
    }

    private RegistrationReceipt receipt(String id, String email, Instant now, Instant expires, Instant resend) {
        String masked = email.substring(0, 1) + "***" + email.substring(email.indexOf('@'));
        return new RegistrationReceipt(id, masked, now, expires, resend,
                "Nếu email đủ điều kiện, mã xác thực đã được gửi. Nếu đã có tài khoản, hãy đăng nhập.");
    }
}
