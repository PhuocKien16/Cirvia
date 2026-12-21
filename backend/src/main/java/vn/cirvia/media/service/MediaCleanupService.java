package vn.cirvia.media.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.media.repository.MediaUploadRepository;
import vn.cirvia.posts.service.PostMediaReferenceService;
import vn.cirvia.users.service.AvatarReferenceService;

@Service
public class MediaCleanupService {
    private final MediaUploadRepository uploads;
    private final MediaStorageService storage;
    private final PostMediaReferenceService posts;
    private final AvatarReferenceService avatars;
    public MediaCleanupService(MediaUploadRepository uploads, MediaStorageService storage,
                               PostMediaReferenceService posts, AvatarReferenceService avatars) {
        this.uploads = uploads; this.storage = storage; this.posts = posts; this.avatars = avatars;
    }
    @Transactional
    public void discard(String key, Long owner) {
        storage.requireOwnedKey(key, owner);
        var row = uploads.lockUrl("/uploads/" + key).orElse(null);
        // An absent row may be a legacy file: never touch it.
        if (row == null) return;
        if (!row.getOwnerId().equals(owner)) throw new BadRequestException("Ảnh không thuộc tài khoản này.");
        if (posts.isReferenced(row.getUrl()) || avatars.isReferenced(row.getUrl())) {
            throw new BadRequestException("Ảnh đã được sử dụng và không thể dọn bỏ.");
        }
        storage.deleteStagedFile(key, owner);
        uploads.delete(row);
    }
}
