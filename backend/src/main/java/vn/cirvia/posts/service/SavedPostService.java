package vn.cirvia.posts.service;

import java.time.Instant;
import java.util.*;
import org.springframework.data.domain.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.common.exception.*;
import vn.cirvia.posts.dto.BookmarkStateDto;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.*;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.service.UserLockService;

@Service
public class SavedPostService {
    private final SavedPostRepository repository;
    private final PostRepository posts;
    private final UserLockService users;
    private final BlockPolicyService blocks;
    public SavedPostService(SavedPostRepository repository, PostRepository posts,
                            UserLockService users, BlockPolicyService blocks) {
        this.repository = repository; this.posts = posts; this.users = users; this.blocks = blocks;
    }

    @Transactional
    public BookmarkStateDto setSaved(Long viewer, Long postId, boolean saved) {
        if (postId == null || postId < 1) throw new BadRequestException("Mã bài viết không hợp lệ.");
        // Projection first; do not cache a mutable Post before waiting for the ordered user locks.
        Long author = posts.bookmarkAuthor(postId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bài viết."));
        var participants = users.lockActiveUsers(List.of(viewer, author));
        blocks.requireInteraction(viewer, author);
        var post = posts.lockForBookmark(postId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bài viết."));
        if (!eligible(post)) throw new ResourceNotFoundException("Bài viết không còn khả dụng.");
        // Current locking read avoids a pre-lock REPEATABLE READ snapshot missing a committed duplicate.
        var existing = repository.current(viewer, postId);
        if (saved && existing.isEmpty()) repository.saveAndFlush(new SavedPost(participants.get(viewer), post, Instant.now()));
        else if (!saved && existing.isPresent()) { repository.delete(existing.get()); repository.flush(); }
        return new BookmarkStateDto(postId, saved, true);
    }

    private boolean eligible(Post post) {
        return post.getVisibility() == PostVisibility.PUBLISHED && post.getDeletedAt() == null
                && post.getAuthor().getStatus() == UserStatus.ACTIVE;
    }

    @Transactional(readOnly = true)
    public Map<Long, BookmarkStateDto> states(Long viewer, Collection<Post> rows) {
        if (rows.isEmpty()) return Map.of();
        var ids = rows.stream().map(Post::getId).toList();
        var authors = rows.stream().map(p -> p.getAuthor().getId()).distinct().toList();
        var saved = viewer == null ? Set.<Long>of() : repository.savedIds(viewer, ids);
        var blocked = viewer == null ? Set.<Long>of() : blocks.blockedUsers(viewer, authors);
        Map<Long, BookmarkStateDto> result = new HashMap<>();
        for (var post : rows) {
            boolean canSave = viewer != null && eligible(post) && !blocked.contains(post.getAuthor().getId());
            result.put(post.getId(), new BookmarkStateDto(post.getId(), canSave && saved.contains(post.getId()), canSave));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public Page<Post> visible(Long viewer, int page, int size) {
        if (page < 0 || page > 10000 || size < 1 || size > 50)
            throw new BadRequestException("Trang phải từ 0 đến 10000; số bài đã lưu mỗi trang từ 1 đến 50.");
        return repository.visible(viewer, PostVisibility.PUBLISHED, UserStatus.ACTIVE, PageRequest.of(page, size));
    }
}
