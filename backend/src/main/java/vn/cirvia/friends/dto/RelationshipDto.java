package vn.cirvia.friends.dto;

public record RelationshipDto(Long userId, State state, Long requestId, Long version, boolean blockedByMe) {
    public RelationshipDto(Long userId, State state, Long requestId, Long version) {
        this(userId, state, requestId, version, false);
    }
    public enum State { NOT_FRIENDS, REQUEST_SENT, REQUEST_RECEIVED, FRIENDS, UNAVAILABLE }
}
