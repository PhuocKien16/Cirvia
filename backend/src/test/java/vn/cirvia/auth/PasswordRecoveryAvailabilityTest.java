package vn.cirvia.auth;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import vn.cirvia.auth.password.*;
import vn.cirvia.auth.registration.*;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.users.repository.UserRepository;
import java.security.SecureRandom;
import java.time.Clock;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class PasswordRecoveryAvailabilityTest {
    private final PasswordResetRepository resets=mock(PasswordResetRepository.class);
    private final UserRepository users=mock(UserRepository.class);
    private final RegistrationCrypto crypto=mock(RegistrationCrypto.class);
    private final RegistrationMailer mail=mock(RegistrationMailer.class);
    private final AuthSendRateLimiter limits=mock(AuthSendRateLimiter.class);
    private PasswordRecoveryService service(boolean enabled) {
        return new PasswordRecoveryService(resets,users,mock(UserSessionRepository.class),crypto,mail,limits,
                mock(PasswordEncoder.class),new SecureRandom(),Clock.systemUTC(),mock(org.springframework.transaction.PlatformTransactionManager.class),enabled,5,20);
    }
    private void uniformUnavailable(PasswordRecoveryService service) {
        RegistrationException known=assertThrows(RegistrationException.class,()->service.request("known@cirvia.test","127.0.0.1"));
        RegistrationException unknown=assertThrows(RegistrationException.class,()->service.request("unknown@cirvia.test","127.0.0.1"));
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE,known.getStatus());assertEquals(known.getCode(),unknown.getCode());
        assertEquals(known.getMessage(),unknown.getMessage());verifyNoInteractions(users,resets,limits);
    }
    @Test void disabledFeatureFailsUniformlyBeforeAccountLookup() {uniformUnavailable(service(false));}
    @Test void missingHmacSecretFailsUniformlyWithoutRegistrationSpecificUiMessage() {
        doThrow(new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,"REGISTRATION_UNAVAILABLE","registration fixture"))
                .when(crypto).requireConfigured();
        uniformUnavailable(service(true));
    }
    @Test void missingMailConfigurationCannotPretendRequestAcceptance() {
        doThrow(new RegistrationException(HttpStatus.SERVICE_UNAVAILABLE,"MAIL_UNAVAILABLE","Dịch vụ email chưa sẵn sàng."))
                .when(mail).requireConfigured();
        uniformUnavailable(service(true));
    }
}
