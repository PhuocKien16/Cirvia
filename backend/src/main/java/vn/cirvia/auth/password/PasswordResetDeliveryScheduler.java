package vn.cirvia.auth.password;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

@Component
@ConditionalOnProperty(name = "app.password-recovery.delivery-enabled", havingValue = "true", matchIfMissing = true)
public class PasswordResetDeliveryScheduler {
    private static final Logger log = LoggerFactory.getLogger(PasswordResetDeliveryScheduler.class);
    private final PasswordResetRepository resets;
    private final PasswordRecoveryService service;
    private final boolean enabled;
    public PasswordResetDeliveryScheduler(PasswordResetRepository resets, PasswordRecoveryService service,
            @org.springframework.beans.factory.annotation.Value("${app.password-recovery.enabled:false}") boolean enabled) {
        this.resets = resets; this.service = service; this.enabled = enabled;
    }
    @Scheduled(fixedDelay = 1000, initialDelay = 1000)
    public void deliverPending() {
        if (!enabled) return;
        for (String id : resets.pendingDeliveryIds(PageRequest.of(0, 5))) {
            try { service.deliver(id); }
            catch (RuntimeException ignored) { log.warn("Password recovery delivery will be retried."); }
        }
    }
}
