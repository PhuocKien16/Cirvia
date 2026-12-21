package vn.cirvia.media.service;

import org.springframework.stereotype.Service;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.media.entity.MediaUpload;
import vn.cirvia.media.repository.MediaUploadRepository;

import javax.imageio.ImageIO;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Service
public class MediaStorageService {
    private static final org.slf4j.Logger LOG = org.slf4j.LoggerFactory.getLogger(MediaStorageService.class);
    public static final long MAX_FILE_SIZE = 5 * 1024 * 1024;
    private static final long MAX_PIXELS = 20_000_000;
    private final Path uploadDir;
    private final MediaUploadRepository uploads;

    public MediaStorageService(MediaUploadRepository uploads,
            @Value("${app.media.upload-dir:uploads}") String directory) {
        this.uploads = uploads;
        this.uploadDir = Path.of(directory).toAbsolutePath().normalize();
    }

    @Transactional
    public String upload(MultipartFile file, Long ownerId) {
        if (file.isEmpty() || file.getSize() > MAX_FILE_SIZE) {
            throw new BadRequestException("Ảnh phải có dung lượng từ 1 byte đến 5 MiB.");
        }
        String name = file.getOriginalFilename();
        String extension = name == null || !name.contains(".") ? "" :
                name.substring(name.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT);
        if (!Set.of("jpg", "jpeg", "png", "webp").contains(extension)) {
            throw new BadRequestException("Chỉ chấp nhận ảnh JPEG, PNG hoặc WebP.");
        }
        try {
            byte[] bytes = file.getBytes();
            if (!validImage(bytes, extension)) {
                throw new BadRequestException("Ảnh hỏng, sai định dạng hoặc vượt quá 20 megapixel.");
            }
            Files.createDirectories(uploadDir);
            String filename = ownerId + "-" + UUID.randomUUID() + "." + extension;
            Path target = uploadDir.resolve(filename);
            // A failed metadata transaction must not leave the newly written file behind.
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override public void afterCompletion(int status) {
                    if (status != STATUS_COMMITTED) {
                        try { Files.deleteIfExists(target); }
                        catch (IOException error) { LOG.warn("Unable to remove a newly staged image after upload rollback."); }
                    }
                }
            });
            Files.write(target, bytes);
            uploads.saveAndFlush(new MediaUpload(ownerId, filename));
            return "/uploads/" + filename;
        } catch (IOException ex) {
            throw new BadRequestException("Không thể đọc hoặc lưu ảnh. Vui lòng thử lại.");
        }
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void validateAvatarReference(String reference, Long ownerId) {
        requirePostUpload(reference, ownerId);
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public Long requirePostUpload(String reference, Long ownerId) {
        if (reference == null || !reference.startsWith("/uploads/")) {
            throw new BadRequestException("Ảnh phải do chính bạn tải lên.");
        }
        String key = reference.substring("/uploads/".length());
        requireOwnedKey(key, ownerId);
        // Lock before checking the disk, so an upload claim cannot race cleanup.
        var upload = uploads.lockUrl(reference).orElse(null);
        if (upload != null && !upload.getOwnerId().equals(ownerId)) {
            throw new BadRequestException("Ảnh không thuộc tài khoản này.");
        }
        Path path = uploadDir.resolve(key).normalize();
        if (!path.startsWith(uploadDir) || !Files.isRegularFile(path)) {
            throw new BadRequestException("Ảnh không tồn tại. Vui lòng tải lại ảnh.");
        }
        // An owned pre-D6A upload remains usable; cleanup never deletes untracked legacy files.
        return upload == null ? null : upload.getId();
    }

    public void requireOwnedKey(String key, Long ownerId) {
        if (key == null || !key.matches(ownerId + "-[a-f0-9-]{36}\\.(jpg|jpeg|png|webp)")) {
            throw new BadRequestException("Ảnh phải do chính bạn tải lên.");
        }
    }

    public void deleteStagedFile(String key, Long ownerId) {
        requireOwnedKey(key, ownerId);
        Path target = uploadDir.resolve(key).normalize();
        if (!target.startsWith(uploadDir)) throw new BadRequestException("Đường dẫn ảnh không hợp lệ.");
        try { Files.deleteIfExists(target); }
        catch (IOException error) { throw new BadRequestException("Chưa thể dọn ảnh tải lên. Vui lòng thử lại."); }
    }

    private boolean validImage(byte[] bytes, String extension) {
        // ImageIO's WebP decoder is provided by TwelveMonkeys; no native library is needed.
        try (var input = ImageIO.createImageInputStream(new ByteArrayInputStream(bytes))) {
            var readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) return false;
            var reader = readers.next();
            try {
                reader.setInput(input);
                String format = reader.getFormatName().toLowerCase(Locale.ROOT);
                String expected = extension.equals("jpg") ? "jpeg" : extension;
                if (!format.equals(expected)) return false;
                long pixels = (long) reader.getWidth(0) * reader.getHeight(0);
                if (pixels < 1 || pixels > MAX_PIXELS) return false;
                return reader.read(0) != null;
            } finally {
                reader.dispose();
            }
        } catch (IOException | RuntimeException ex) {
            return false;
        }
    }
}
