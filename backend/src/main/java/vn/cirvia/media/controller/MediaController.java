package vn.cirvia.media.controller;

import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import vn.cirvia.common.security.UserPrincipal;
import vn.cirvia.media.service.MediaStorageService;
import vn.cirvia.media.service.MediaCleanupService;
import vn.cirvia.media.service.MediaLeaseCleanupService;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/media")
public class MediaController {
    private final MediaStorageService mediaStorage;
    private final MediaCleanupService cleanup;
    private final MediaLeaseCleanupService leases;

    public MediaController(MediaStorageService mediaStorage, MediaCleanupService cleanup, MediaLeaseCleanupService leases) {
        this.mediaStorage = mediaStorage;
        this.cleanup = cleanup;
        this.leases = leases;
    }

    @PostMapping(value = "/upload", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<Map<String, String>> uploadImage(
            @RequestParam("file") MultipartFile file,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        leases.beforeUpload(principal.getId());
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(Map.of("url", mediaStorage.upload(file, principal.getId())));
    }

    @DeleteMapping("/uploads/{storageKey}")
    public ResponseEntity<Void> discardUpload(@PathVariable String storageKey,
            @AuthenticationPrincipal UserPrincipal principal) {
        if (principal == null) return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        cleanup.discard(storageKey, principal.getId());
        return ResponseEntity.noContent().build();
    }
}
