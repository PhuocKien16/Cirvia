package vn.cirvia.auth.registration;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "registration_rate_limits")
public class RegistrationRateBucket {
    @Id @Column(name = "bucket_key", length = 66) String key;
    @Column(name = "window_started_at", nullable = false) Instant windowStartedAt;
    @Column(nullable = false) int submissions;
    protected RegistrationRateBucket() { }
}
