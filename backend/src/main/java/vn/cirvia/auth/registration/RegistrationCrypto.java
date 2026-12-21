package vn.cirvia.auth.registration;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.Locale;

@Component
public class RegistrationCrypto {
    private final String secret;
    private final SecureRandom random;

    public RegistrationCrypto(@Value("${app.registration.otp-secret:}") String secret, SecureRandom random) {
        this.secret = secret;
        this.random = random;
    }

    public void requireConfigured() {
        if (secret.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE, "REGISTRATION_UNAVAILABLE",
                    "Đăng ký xác thực email chưa sẵn sàng. Vui lòng thử lại sau.");
        }
    }

    public String newCode() { return String.format(Locale.ROOT, "%06d", random.nextInt(1_000_000)); }

    public String hmac(String text) {
        requireConfigured();
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            return HexFormat.of().formatHex(mac.doFinal(text.getBytes(StandardCharsets.UTF_8)));
        } catch (java.security.GeneralSecurityException ex) { throw new IllegalStateException("OTP cryptography unavailable"); }
    }

    public boolean matches(String stored, String id, String code) {
        return stored != null && MessageDigest.isEqual(stored.getBytes(StandardCharsets.US_ASCII),
                hmac("otp:" + id + ":" + code).getBytes(StandardCharsets.US_ASCII));
    }
}
