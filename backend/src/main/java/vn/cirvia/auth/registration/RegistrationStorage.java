package vn.cirvia.auth.registration;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import java.sql.Timestamp;
import java.time.Instant;

@Repository
public class RegistrationStorage {
    private final JdbcTemplate jdbc;
    public RegistrationStorage(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    public void ensureRateBucket(String key, Instant now) {
        jdbc.update("insert into registration_rate_limits (bucket_key, window_started_at, submissions) values (?, ?, 0) "
                + "on duplicate key update bucket_key = bucket_key", key, Timestamp.from(now));
    }

    public void deleteExpiredBefore(Instant before) {
        Timestamp cutoff = Timestamp.from(before);
        jdbc.update("delete from pending_registrations where expires_at < ? limit 500", cutoff);
        jdbc.update("delete from registration_rate_limits where window_started_at < ? limit 500", cutoff);
    }
}
