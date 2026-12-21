package vn.cirvia.likes.repository;

public interface PostLikeSummary {
    Long getPostId();
    long getTotal();
    long getViewerLikes();
}
