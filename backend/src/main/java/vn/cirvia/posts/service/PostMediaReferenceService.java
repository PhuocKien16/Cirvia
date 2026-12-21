package vn.cirvia.posts.service;

import org.springframework.stereotype.Service;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.posts.repository.PostMediaRepository;

@Service
public class PostMediaReferenceService {
    private final PostRepository posts;
    private final PostMediaRepository media;
    public PostMediaReferenceService(PostRepository posts, PostMediaRepository media) {
        this.posts = posts; this.media = media;
    }
    public boolean isReferenced(String url) {
        return posts.existsByImageUrl(url) || media.existsByUrl(url);
    }
}
