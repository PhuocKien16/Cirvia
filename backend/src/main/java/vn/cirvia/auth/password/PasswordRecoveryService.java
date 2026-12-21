package vn.cirvia.auth.password;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.auth.registration.*;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

@Service
public class PasswordRecoveryService {
    private static final Logger log = LoggerFactory.getLogger(PasswordRecoveryService.class);
    private final PasswordResetRepository resets;
    private final UserRepository users;
    private final UserSessionRepository sessions;
    private final RegistrationCrypto crypto;
    private final RegistrationMailer mail;
    private final AuthSendRateLimiter limits;
    private final PasswordEncoder passwords;
    private final SecureRandom random;
    private final Clock clock;
    private final TransactionTemplate deliveryTransactions;
    private final boolean enabled;
    private final int emailLimit, ipLimit;

    public PasswordRecoveryService(PasswordResetRepository resets, UserRepository users,
            UserSessionRepository sessions, RegistrationCrypto crypto, RegistrationMailer mail,
            AuthSendRateLimiter limits, PasswordEncoder passwords, SecureRandom random, Clock clock, PlatformTransactionManager transactions,
            @Value("${app.password-recovery.enabled:false}") boolean enabled,
            @Value("${app.password-recovery.email-hourly-limit:5}") int emailLimit,
            @Value("${app.password-recovery.ip-hourly-limit:20}") int ipLimit) {
        this.resets = resets; this.users = users; this.sessions = sessions; this.crypto = crypto;
        this.mail = mail; this.limits = limits; this.passwords = passwords; this.random = random;
        this.clock = clock; this.enabled = enabled; this.emailLimit = emailLimit; this.ipLimit = ipLimit;
        this.deliveryTransactions = new TransactionTemplate(transactions);
    }

    private void requireEnabled() {
        requirePasswordFeature();
        try { crypto.requireConfigured(); }
        catch (RegistrationException ignored) { throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,
                "PASSWORD_RECOVERY_UNAVAILABLE", "Xác thực đặt lại mật khẩu chưa sẵn sàng. Vui lòng thử lại sau."); }
        mail.requireConfigured();
    }

    private void requirePasswordFeature() {
        if (!enabled) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE, "PASSWORD_RECOVERY_UNAVAILABLE",
                "Quản lý mật khẩu chưa sẵn sàng. Vui lòng thử lại sau.");
    }

    @Transactional(noRollbackFor = RegistrationException.class)
    public PasswordRecoveryReceipt request(String email, String ip) {
        requireEnabled();
        email = email.trim().toLowerCase(java.util.Locale.ROOT);
        Instant now = clock.instant();
        limits.consume("password-reset", email, ip, emailLimit, ipLimit, now);
        String key = crypto.hmac("password-reset:email:" + email);
        PasswordResetRequest r = resets.findEmailLocked(key).orElse(null);
        if (r != null && r.resendAvailableAt.isAfter(now)) return receipt(r, now);
        if (r == null) {
            r = new PasswordResetRequest(); r.id = UUID.randomUUID().toString();
            r.emailKey = key; r.createdAt = now;
        }
        User user = users.findByEmail(email).orElse(null);
        r.userId = eligible(user, key) ? user.getId() : null;
        queue(r, now);
        return receipt(resets.saveAndFlush(r), now);
    }

    @Transactional(noRollbackFor = RegistrationException.class)
    public PasswordRecoveryReceipt resend(String id, String ip) {
        requireEnabled();
        Instant now = clock.instant();
        String key = resets.emailKeyForId(id).orElseThrow(this::invalidCode);
        limits.consumeResetKey(key, ip, emailLimit, ipLimit, now);
        PasswordResetRequest r = resets.findLocked(id).orElseThrow(this::invalidCode);
        if (r.resendAvailableAt.isAfter(now)) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS,
                "PASSWORD_RESET_COOLDOWN", "Vui lòng chờ trước khi gửi lại mã.",
                Math.max(1, r.resendAvailableAt.getEpochSecond() - now.getEpochSecond()));
        queue(r, now);
        return receipt(r, now);
    }

    private void queue(PasswordResetRequest r, Instant now) {
        r.sendPending = true; r.resendAvailableAt = now.plusSeconds(60);
        if (r.expiresAt == null) r.expiresAt = now.plusSeconds(300);
        r.grantHmac = null; r.grantExpiresAt = null;
    }

    private record Delivery(String id, Instant generation, Long userId, String emailKey, String code, String hmac) {
        @Override public String toString() { return "PasswordResetDelivery[redacted]"; }
    }

    /** Claim/finalize in short transactions; SMTP never holds a database lock. */
    public void deliver(String id) {
        if (!enabled) return;
        Delivery delivery = deliveryTransactions.execute(status -> {
            PasswordResetRequest r = resets.findLocked(id).orElse(null);
            if (r == null || !r.sendPending) return null;
            r.sendPending = false;
            String code = crypto.newCode();
            int collisions = 0;
            while (matches(r.otpHmac, codeHmac(r.id, code))) {
                if (++collisions >= 8) { log.warn("Password recovery code generation unavailable."); return null; }
                code = crypto.newCode();
            }
            return new Delivery(r.id, r.resendAvailableAt, r.userId, r.emailKey, code, codeHmac(r.id, code));
        });
        if (delivery == null) return;
        User user = delivery.userId == null ? null : users.findById(delivery.userId).orElse(null);
        String recipient = user == null ? "" : user.getEmail().trim().toLowerCase(java.util.Locale.ROOT);
        if (eligible(user, delivery.emailKey)) {
            try { mail.sendPasswordResetCode(recipient, delivery.code); }
            catch (RegistrationException ignored) {
                // No addresses, codes, transport causes or request bodies in diagnostics.
                log.warn("Password recovery email could not be delivered; cooldown-bound retry is available.");
                return;
            }
        }
        deliveryTransactions.executeWithoutResult(status -> {
            PasswordResetRequest r = resets.findLocked(delivery.id).orElse(null);
            // A verified grant, newer resend or password mutation supersedes this job.
            if (r == null || r.sendPending || r.grantHmac != null || !delivery.generation.equals(r.resendAvailableAt)) return;
            r.otpHmac = delivery.hmac; r.expiresAt = clock.instant().plusSeconds(300); r.failedAttempts = 0;
        });
    }

    @Transactional(noRollbackFor = RegistrationException.class)
    public PasswordResetGrant verify(String id, String code) {
        requireEnabled();
        PasswordResetRequest r = resets.findLocked(id).orElseThrow(this::invalidCode);
        if (r.failedAttempts >= 5) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS,
                "PASSWORD_RESET_ATTEMPTS", "Đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.");
        Instant now = clock.instant();
        if (r.otpHmac == null || !r.expiresAt.isAfter(now)) throw invalidCode();
        if (!matches(r.otpHmac, codeHmac(id, code))) {
            r.failedAttempts++;
            if (r.failedAttempts >= 5) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS,
                    "PASSWORD_RESET_ATTEMPTS", "Đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.");
            throw invalidCode();
        }
        User user = r.userId == null ? null : users.findById(r.userId).orElse(null);
        if (!eligible(user, r.emailKey)) throw invalidCode();
        byte[] bytes = new byte[32]; random.nextBytes(bytes);
        String token = "pr_" + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        r.grantHmac = grantHmac(token); r.grantExpiresAt = now.plusSeconds(300);
        r.otpHmac = null; r.sendPending = false;
        return new PasswordResetGrant(token, now, r.grantExpiresAt);
    }

    @Transactional
    public void reset(String token, String newPassword) {
        requireEnabled();
        String hash = grantHmac(token);
        Long userId = resets.userForGrant(hash).orElseThrow(this::invalidGrant);
        // Same lock order as login and authenticated password change.
        User user = users.findLockedById(userId).orElseThrow(this::invalidGrant);
        PasswordResetRequest r = resets.findGrantLocked(hash).orElseThrow(this::invalidGrant);
        if (!userId.equals(r.userId) || !eligible(user, r.emailKey)
                || r.grantExpiresAt == null || !r.grantExpiresAt.isAfter(clock.instant())) throw invalidGrant();
        validateNewPassword(newPassword, user);
        replacePassword(user, newPassword);
    }

    @Transactional
    public void change(Long principalUserId, String currentPassword, String newPassword) {
        // Authenticated change does not depend on SMTP availability.
        requirePasswordFeature();
        User user = users.findLockedById(principalUserId).orElseThrow(this::invalidGrant);
        if (user.getStatus() != UserStatus.ACTIVE) throw new RegistrationException(HttpStatus.UNAUTHORIZED,
                "UNAUTHORIZED", "Phiên đăng nhập không còn hợp lệ.");
        boolean validCurrentPassword;
        try { validCurrentPassword = passwords.matches(currentPassword, user.getPasswordHash()); }
        catch (IllegalArgumentException ignored) { validCurrentPassword = false; }
        if (!validCurrentPassword) throw new RegistrationException(HttpStatus.BAD_REQUEST,
                "CURRENT_PASSWORD_INVALID", "Mật khẩu hiện tại không đúng.");
        validateNewPassword(newPassword, user);
        replacePassword(user, newPassword);
    }

    private void replacePassword(User user, String newPassword) {
        user.setPasswordHash(passwords.encode(newPassword));
        sessions.revokeAllForUser(user.getId(), clock.instant());
        resets.deleteForUser(user.getId());
    }

    private void validateNewPassword(String value, User user) {
        if (value == null || value.length() < 8 || value.length() > 128
                || value.getBytes(StandardCharsets.UTF_8).length > 72) throw new RegistrationException(
                HttpStatus.BAD_REQUEST, "PASSWORD_POLICY", "Mật khẩu cần ít nhất 8 ký tự và tối đa 72 byte UTF-8.");
        if (passwords.matches(value, user.getPasswordHash())) throw new RegistrationException(HttpStatus.BAD_REQUEST,
                "PASSWORD_UNCHANGED", "Mật khẩu mới phải khác mật khẩu hiện tại.");
    }

    private String codeHmac(String id, String code) { return crypto.hmac("password-reset:otp:" + id + ":" + code); }
    private boolean eligible(User user, String emailKey) {
        return user != null && user.getStatus() == UserStatus.ACTIVE && emailKey.equals(
                crypto.hmac("password-reset:email:" + user.getEmail().trim().toLowerCase(java.util.Locale.ROOT)));
    }
    private String grantHmac(String token) { return crypto.hmac("password-reset:grant:" + token); }
    private boolean matches(String first, String second) {
        return first != null && MessageDigest.isEqual(first.getBytes(StandardCharsets.US_ASCII), second.getBytes(StandardCharsets.US_ASCII));
    }
    private RegistrationException invalidCode() {
        return new RegistrationException(HttpStatus.BAD_REQUEST, "PASSWORD_RESET_INVALID",
                "Mã hoặc yêu cầu không hợp lệ, đã dùng hoặc hết hạn. Hãy kiểm tra lại hoặc yêu cầu mã mới.");
    }
    private RegistrationException invalidGrant() {
        return new RegistrationException(HttpStatus.BAD_REQUEST, "PASSWORD_RESET_GRANT_INVALID",
                "Quyền đặt lại mật khẩu không hợp lệ hoặc hết hạn. Vui lòng xác thực lại email.");
    }
    private PasswordRecoveryReceipt receipt(PasswordResetRequest r, Instant now) {
        return new PasswordRecoveryReceipt(r.id, now, r.expiresAt, r.resendAvailableAt,
                "Yêu cầu đã được tiếp nhận. Nếu email đủ điều kiện, bạn sẽ nhận được mã. Hãy kiểm tra cả thư rác; nếu chưa nhận, thử gửi lại sau.");
    }
}
