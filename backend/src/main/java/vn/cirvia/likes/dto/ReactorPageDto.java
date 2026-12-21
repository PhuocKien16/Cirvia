package vn.cirvia.likes.dto;

import java.util.List;

public record ReactorPageDto(List<ReactorDto> items, long totalElements, long totalPages,
                             int currentPage, VisibleReactionSummaryDto visibleSummary) {
    public ReactorPageDto { items = List.copyOf(items); }
}
