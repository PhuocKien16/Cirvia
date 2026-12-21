package vn.cirvia.posts.dto;

import com.fasterxml.jackson.annotation.JsonProperty;

public record BookmarkStateDto(Long postId, @JsonProperty("isSaved") boolean saved, boolean canSave) {}
