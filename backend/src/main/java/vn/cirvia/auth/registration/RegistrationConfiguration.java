package vn.cirvia.auth.registration;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import java.security.SecureRandom;
import java.time.Clock;

@Configuration
@EnableScheduling
public class RegistrationConfiguration {
    @Bean public Clock registrationClock() { return Clock.systemUTC(); }
    @Bean public SecureRandom registrationRandom() { return new SecureRandom(); }
}
