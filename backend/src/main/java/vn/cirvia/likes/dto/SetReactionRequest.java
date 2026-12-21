package vn.cirvia.likes.dto;

import com.fasterxml.jackson.annotation.JsonAnySetter;
import jakarta.validation.constraints.NotNull;
import vn.cirvia.likes.ReactionType;
import vn.cirvia.common.exception.BadRequestException;

public record SetReactionRequest(@NotNull ReactionType type) {
    @JsonAnySetter public void unknown(String field,Object ignored) {
        throw new BadRequestException("Trường yêu cầu cảm xúc không được hỗ trợ.");
    }
}
