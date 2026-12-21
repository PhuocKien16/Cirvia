package vn.cirvia.media.service;

import org.springframework.stereotype.Service;
import org.springframework.data.domain.PageRequest;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.media.repository.MediaUploadRepository;
import java.time.Instant;
import java.time.temporal.ChronoUnit;

/** Bounded owner-only recovery for an upload whose response/authentication was lost. */
@Service
public class MediaLeaseCleanupService {
    private static final org.slf4j.Logger LOG = org.slf4j.LoggerFactory.getLogger(MediaLeaseCleanupService.class);
    private final MediaUploadRepository uploads;
    private final MediaCleanupService cleanup;
    public MediaLeaseCleanupService(MediaUploadRepository uploads, MediaCleanupService cleanup) {
        this.uploads = uploads; this.cleanup = cleanup;
    }
    public void beforeUpload(Long owner) {
        var candidates = uploads.unusedBefore(owner, Instant.now().minus(24, ChronoUnit.HOURS), PageRequest.of(0, 5));
        for (var row : candidates) {
            try {
                // Each proxy call starts a fresh transaction, locking before its reference read.
                // A claim committed after candidate selection therefore remains protected.
                cleanup.discard(row.getStorageKey(), owner);
            } catch (BadRequestException failure) {
                LOG.warn("An expired staged image was retained during safe cleanup.");
            }
        }
    }
}
