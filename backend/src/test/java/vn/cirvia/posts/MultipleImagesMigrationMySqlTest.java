package vn.cirvia.posts;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import java.sql.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named = "TASK_D6A_MYSQL_URL", matches = ".+")
class MultipleImagesMigrationMySqlTest {
    private Map<String, String> snapshot(Connection connection) throws Exception {
        var result = new TreeMap<String, String>();
        for (String table : List.of("posts", "users", "user_sessions", "comments", "post_likes", "saved_posts")) {
            var digest = MessageDigest.getInstance("SHA-256");
            try (var rows = connection.createStatement().executeQuery("SELECT * FROM " + table + " ORDER BY 1,2")) {
                while (rows.next()) for (int column = 1; column <= rows.getMetaData().getColumnCount(); column++) {
                    digest.update(Objects.toString(rows.getString(column), "<NULL>").getBytes(StandardCharsets.UTF_8));
                    digest.update((byte) 0);
                }
            }
            result.put(table, HexFormat.of().formatHex(digest.digest()));
        }
        return result;
    }
    @Test void additiveV12PreservesLegacyDataWithoutBackfill() throws Exception {
        String url = System.getenv("TASK_D6A_MYSQL_URL");
        assertTrue(url.matches("jdbc:mysql://127\\.0\\.0\\.1:3308/cirvia_d6a_qa_[a-zA-Z0-9_]+(?:\\?.*)?"), "Dedicated D6A QA schema required");
        String user = System.getenv().getOrDefault("TASK_D6A_MYSQL_USER", "root");
        String password = System.getenv().getOrDefault("TASK_D6A_MYSQL_PASSWORD", "");
        try (var connection = DriverManager.getConnection(url, user, password)) {
            var before = snapshot(connection);
            var locations = new ArrayList<>(List.of("classpath:db/migration", "classpath:db/vendor/mysql"));
            if (!Files.exists(Path.of("src/main/resources/db/migration/V12__post_multiple_images.sql"))) {
                locations.add("filesystem:src/main/resources/db/proposed");
            }
            var flyway = Flyway.configure().dataSource(url, user, password)
                    .cleanDisabled(true).locations(locations.toArray(String[]::new)).load();
            var migrated = flyway.migrate();
            assertEquals("12", flyway.info().current().getVersion().getVersion());
            assertTrue(migrated.migrationsExecuted <= 1);
            assertEquals(before, snapshot(connection));
            for (String table : List.of("post_media", "media_uploads")) {
                try (var rows = connection.createStatement().executeQuery("SELECT COUNT(*) FROM " + table)) {
                    rows.next(); assertEquals(0, rows.getInt(1), "V12 does not backfill or seed media");
                }
            }
        }
    }
}
