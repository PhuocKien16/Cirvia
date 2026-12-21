package vn.cirvia.auth;

import java.sql.*;
import java.util.UUID;
import java.util.Locale;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named = "TASK16_MYSQL_URL", matches = ".+")
class RegistrationMigrationMySqlTest {
    @Test void additiveV10PreservesLegacyAccountsAndFlywayHistory() throws Exception {
        String url = System.getenv("TASK16_MYSQL_URL");
        assertTrue(url.startsWith("jdbc:mysql://127.0.0.1:3308/cirvia_task16_")
                || url.startsWith("jdbc:mysql://127.0.0.1:3306/cirvia_task16_maria_"),
                "Only isolated Task 16 databases are authorized");
        String user = System.getenv().getOrDefault("TASK16_MYSQL_USER", "root");
        String password = System.getenv().getOrDefault("TASK16_MYSQL_PASSWORD", "");
        String vendor;
        try (Connection connection = DriverManager.getConnection(url, user, password)) {
            var metadata = connection.getMetaData();
            vendor = (metadata.getDatabaseProductName() + " " + metadata.getDatabaseProductVersion())
                    .toLowerCase(Locale.ROOT).contains("mariadb") ? "mariadb" : "mysql";
        }
        String[] locations = {"classpath:db/migration", "classpath:db/vendor/" + vendor};
        Flyway.configure().dataSource(url, user, password).locations(locations).target("9").load().migrate();
        String email = "legacy-" + UUID.randomUUID() + "@cirvia.test";
        var encoder = new BCryptPasswordEncoder(12);
        String passwordHash = encoder.encode("Legacy-test-password!");
        long count;
        try (Connection c = DriverManager.getConnection(url, user, password)) {
            try (PreparedStatement insert = c.prepareStatement("insert into users (email,password_hash,display_name,role,status,created_at,updated_at) values (?,?,?,'ADMIN','ACTIVE',CURRENT_TIMESTAMP(6),CURRENT_TIMESTAMP(6))")) {
                insert.setString(1, email); insert.setString(2, passwordHash); insert.setString(3, "Legacy test"); insert.executeUpdate();
            }
            try (ResultSet r = c.createStatement().executeQuery("select count(*) from users")) { r.next(); count = r.getLong(1); }
        }
        assertEquals(1, Flyway.configure().dataSource(url, user, password).locations(locations).load().migrate().migrationsExecuted);
        try (Connection c = DriverManager.getConnection(url, user, password)) {
            try (ResultSet r = c.createStatement().executeQuery("select count(*) from users")) { r.next(); assertEquals(count, r.getLong(1)); }
            try (PreparedStatement find = c.prepareStatement("select password_hash,role,status from users where email=?")) {
                find.setString(1, email);
                try (ResultSet r = find.executeQuery()) {
                    assertTrue(r.next()); assertEquals(passwordHash, r.getString(1));
                    assertTrue(encoder.matches("Legacy-test-password!", r.getString(1)));
                    assertEquals("ADMIN", r.getString(2)); assertEquals("ACTIVE", r.getString(3));
                }
            }
            try (ResultSet r = c.createStatement().executeQuery("select count(*) from flyway_schema_history where success=true and version in ('1','2','3','4','5','6','7','8','9','10')")) {
                r.next(); assertEquals(10, r.getInt(1));
            }
        }
    }
}
