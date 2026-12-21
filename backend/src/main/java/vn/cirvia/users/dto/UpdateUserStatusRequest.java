package vn.cirvia.users.dto;

import jakarta.validation.constraints.NotNull;
import vn.cirvia.users.entity.UserStatus;

public record UpdateUserStatusRequest(@NotNull UserStatus status) { }
