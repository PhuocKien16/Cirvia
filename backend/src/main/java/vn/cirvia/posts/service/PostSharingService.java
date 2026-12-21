package vn.cirvia.posts.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.repository.PostRepository;

/** The Posts module owns current visibility. Chat stores references, never a content snapshot. */
@Service
@Transactional(readOnly=true)
public class PostSharingService {
    public record Preview(String authorDisplayName, String textExcerpt, String thumbnailUrl) {
        @Override public String toString() { return "PostPreview[redacted]"; }
    }
    private final PostRepository posts;
    private final PostMediaService media;
    public PostSharingService(PostRepository posts, PostMediaService media) { this.posts=posts; this.media=media; }

    public void requireShare(long postId, long sender, long recipient) {
        if (posts.accessibleSharedPosts(sender,List.of(postId)).isEmpty()
                || posts.accessibleSharedPosts(recipient,List.of(postId)).isEmpty()) {
            throw new ResourceNotFoundException("Bài viết không còn khả dụng.");
        }
    }

    public Map<Long,Preview> previews(long viewer, Collection<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        var visible=posts.accessibleSharedPosts(viewer,ids);
        // Only authorized post IDs reach the media query. Two bounded queries, independent of page size.
        var images=media.forPosts(visible.stream().map(p -> p.getId()).toList());
        Map<Long,Preview> result=new HashMap<>();
        for (var post:visible) {
            var photos=images.getOrDefault(post.getId(),List.of());
            String thumbnail=photos.isEmpty()?post.getImageUrl():photos.get(0).url();
            String text=post.getText();
            if (text.codePointCount(0,text.length())>180) text=text.substring(0,text.offsetByCodePoints(0,180))+"…";
            result.put(post.getId(),new Preview(post.getAuthor().getDisplayName(),text,thumbnail));
        }
        return result;
    }
}
