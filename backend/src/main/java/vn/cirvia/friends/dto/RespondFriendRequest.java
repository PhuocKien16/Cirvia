package vn.cirvia.friends.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

public record RespondFriendRequest(@NotNull @Min(0) Long version) {}
