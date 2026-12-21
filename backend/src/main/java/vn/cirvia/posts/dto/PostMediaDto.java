package vn.cirvia.posts.dto;

import vn.cirvia.posts.entity.PostMedia;

public record PostMediaDto(Long id, String type, String url, int sortOrder) {
    public static PostMediaDto from(PostMedia row) {
        return new PostMediaDto(row.getId(), "IMAGE", row.getUrl(), row.getSortOrder());
    }
}
