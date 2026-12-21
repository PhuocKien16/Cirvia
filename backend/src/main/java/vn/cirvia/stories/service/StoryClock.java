package vn.cirvia.stories.service;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import org.springframework.stereotype.Component;

/** A single injectable time boundary; tests advance it without sleeps. */
@Component
public class StoryClock {
    public Instant now() { return Instant.now().truncatedTo(ChronoUnit.MICROS); }
}
