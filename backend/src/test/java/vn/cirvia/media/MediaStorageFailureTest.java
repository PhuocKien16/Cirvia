package vn.cirvia.media;

import org.junit.jupiter.api.Test;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.media.repository.MediaUploadRepository;
import vn.cirvia.media.service.MediaStorageService;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.file.*;
import javax.imageio.ImageIO;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class MediaStorageFailureTest {
    private MockMultipartFile image() throws Exception {
        var bytes = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB), "png", bytes);
        return new MockMultipartFile("file", "valid.png", "image/png", bytes.toByteArray());
    }
    @Test void metadataRollbackRemovesExactlyTheNewlyWrittenFile() throws Exception {
        Files.createDirectories(Path.of("target/d6a"));
        var directory = Files.createTempDirectory(Path.of("target/d6a"), "rollback-");
        var repository = mock(MediaUploadRepository.class);
        when(repository.saveAndFlush(any())).thenThrow(new DataIntegrityViolationException("test metadata failure"));
        var storage = new MediaStorageService(repository, directory.toString());
        TransactionSynchronizationManager.initSynchronization();
        try {
            assertThrows(DataIntegrityViolationException.class, () -> storage.upload(image(), 123L));
            for (var callback : TransactionSynchronizationManager.getSynchronizations()) {
                callback.afterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK);
            }
            try (var files = Files.list(directory)) { assertEquals(0, files.count()); }
        } finally {
            TransactionSynchronizationManager.clearSynchronization(); Files.deleteIfExists(directory);
        }
    }
    @Test void storageFailureIsSanitizedAndDoesNotCreateMetadata() throws Exception {
        Files.createDirectories(Path.of("target/d6a"));
        var file = Files.createTempFile(Path.of("target/d6a"), "not-a-directory-", ".tmp");
        var repository = mock(MediaUploadRepository.class);
        var storage = new MediaStorageService(repository, file.toString());
        try {
            var error = assertThrows(BadRequestException.class, () -> storage.upload(image(), 123L));
            assertFalse(error.getMessage().contains(file.toString())); verifyNoInteractions(repository);
        } finally { Files.deleteIfExists(file); }
    }
}
