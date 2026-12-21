package vn.cirvia.posts.service;

import org.springframework.stereotype.Service;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.media.service.MediaStorageService;
import vn.cirvia.posts.dto.PostMediaDto;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostMedia;
import vn.cirvia.posts.repository.PostMediaRepository;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class PostMediaService {
    private final PostMediaRepository repository;
    private final MediaStorageService storage;
    public PostMediaService(PostMediaRepository repository, MediaStorageService storage) {
        this.repository = repository; this.storage = storage;
    }

    public Map<Long, List<PostMediaDto>> forPosts(Collection<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        return repository.findByPostIdInOrderByPostIdAscSortOrderAsc(ids).stream()
                .collect(Collectors.groupingBy(PostMedia::getPostId,
                        Collectors.mapping(PostMediaDto::from, Collectors.toList())));
    }

    public List<String> currentUrls(Post post) {
        var rows = repository.findByPostIdOrderBySortOrderAsc(post.getId());
        if (!rows.isEmpty()) return rows.stream().map(PostMedia::getUrl).toList();
        return post.getImageUrl() == null || post.getImageUrl().isBlank()
                ? List.of() : List.of(post.getImageUrl());
    }

    /** Caller holds the post write lock, except for a newly inserted post. */
    public void replace(Post post, Long owner, List<String> requested) {
        if (requested.size() > 5) throw new BadRequestException("Mỗi bài viết tối đa 5 ảnh.");
        var urls = new ArrayList<String>();
        for (String value : requested) {
            if (value == null || value.isBlank() || value.length() > 500) {
                throw new BadRequestException("Đường dẫn ảnh không hợp lệ.");
            }
            urls.add(value.trim());
        }
        if (new HashSet<>(urls).size() != urls.size()) {
            throw new BadRequestException("Danh sách ảnh không được trùng lặp.");
        }
        var existing = repository.findByPostIdOrderBySortOrderAsc(post.getId());
        var retained = existing.stream().collect(Collectors.toMap(PostMedia::getUrl, row -> row));
        var legacy = post.getImageUrl();
        var uploadIds = new HashMap<String, Long>();
        // Stable lock order also serializes claims against cleanup of staged uploads.
        for (String url : urls.stream().sorted().toList()) {
            if (!retained.containsKey(url) && !url.equals(legacy)) {
                uploadIds.put(url, storage.requirePostUpload(url, owner));
            }
        }
        repository.deleteAll(existing.stream().filter(row -> !urls.contains(row.getUrl())).toList());
        repository.flush();
        // Move retained rows out of final slots before reordering; keep their real IDs.
        for (var row : existing) if (urls.contains(row.getUrl())) row.setSortOrder(row.getSortOrder() + 10);
        repository.flush();
        for (int index = 0; index < urls.size(); index++) {
            String url = urls.get(index);
            var row = retained.get(url);
            if (row == null) row = new PostMedia(post.getId(), uploadIds.get(url), url, index);
            else row.setSortOrder(index);
            repository.save(row);
        }
        repository.flush();
        post.setImageUrl(urls.isEmpty() ? null : urls.get(0));
    }
}
