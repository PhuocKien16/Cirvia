package vn.cirvia.common.bootstrap;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.repository.UserRepository;

@Component
public class DataInitializer implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(DataInitializer.class);

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final boolean seedDemoEnabled;

    public DataInitializer(UserRepository userRepository,
                           PasswordEncoder passwordEncoder,
                           @Value("${app.bootstrap.seed-demo:false}") boolean seedDemoEnabled) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.seedDemoEnabled = seedDemoEnabled;
    }

    @Override
    public void run(String... args) {
        if (!seedDemoEnabled) {
            log.info("Demo data seeding is disabled (app.bootstrap.seed-demo=false). No accounts created automatically.");
            return;
        }

        log.warn("DEVELOPMENT MODE: Seeding demo accounts (app.bootstrap.seed-demo=true)...");

        String adminEmail = "admin@cirvia.vn";
        if (!userRepository.existsByEmail(adminEmail)) {
            User admin = new User(
                    adminEmail,
                    passwordEncoder.encode("Admin@Cirvia2026!"),
                    "Cirvia Admin",
                    UserRole.ADMIN
            );
            userRepository.save(admin);
            log.info("Created development admin user: {}", adminEmail);
        }

        String testUserEmail = "user@cirvia.vn";
        if (!userRepository.existsByEmail(testUserEmail)) {
            User demoUser = new User(
                    testUserEmail,
                    passwordEncoder.encode("User@Cirvia2026!"),
                    "Cirvia Demo User",
                    UserRole.USER
            );
            userRepository.save(demoUser);
            log.info("Created development test user: {}", testUserEmail);
        }
    }
}
