package vn.cirvia.auth;

import org.springframework.context.annotation.*;
import vn.cirvia.auth.registration.RegistrationMailer;
import vn.cirvia.auth.registration.RegistrationException;
import org.springframework.http.HttpStatus;
import java.util.concurrent.ConcurrentHashMap;

// Test source only: never packaged into the application JAR.
@Configuration
@Profile("test")
public class RegistrationTestMailConfiguration {
    @Bean @Primary
    public RecordingMailer recordingRegistrationMailer() { return new RecordingMailer(); }

    public static class RecordingMailer implements RegistrationMailer {
        public static final ConcurrentHashMap<String, String> codes = new ConcurrentHashMap<>();
        public static final ConcurrentHashMap<String, String> resetCodes = new ConcurrentHashMap<>();
        public volatile boolean fail;
        @Override public void requireConfigured() { }
        @Override public void sendPasswordResetCode(String email, String code) {
            if (fail) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,
                    "MAIL_UNAVAILABLE", "Chưa thể gửi email xác thực. Vui lòng thử lại sau.");
            resetCodes.put(email, code);
        }
        @Override public void sendCode(String email, String code) {
            if (fail) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,
                    "MAIL_UNAVAILABLE", "Chưa thể gửi email xác thực. Vui lòng thử lại sau.");
            codes.put(email, code);
        }
        @Override public void sendExistingAccountNotice(String email) {
            if (fail) throw new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,
                    "MAIL_UNAVAILABLE", "Chưa thể gửi email xác thực. Vui lòng thử lại sau.");
        }
    }
}
