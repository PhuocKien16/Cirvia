package vn.cirvia.friends.dto;

import org.springframework.data.domain.Page;
import java.util.List;

public record FriendsPageDto(List<FriendDto> content, long totalElements, int totalPages,
                             int number, int size, long totalFriends) {
    public static FriendsPageDto from(Page<FriendDto> page, long totalFriends) {
        return new FriendsPageDto(page.getContent(), page.getTotalElements(), page.getTotalPages(),
                page.getNumber(), page.getSize(), totalFriends);
    }
}
