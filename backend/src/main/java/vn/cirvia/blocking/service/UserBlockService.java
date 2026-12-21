package vn.cirvia.blocking.service;

import java.time.Instant;
import java.util.List;
import org.springframework.data.domain.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.blocking.dto.BlockedUserDto;
import vn.cirvia.blocking.entity.UserBlock;
import vn.cirvia.blocking.repository.UserBlockRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.friends.dto.RelationshipDto;
import vn.cirvia.friends.service.FriendRequestService;
import vn.cirvia.users.service.UserLockService;

@Service
public class UserBlockService {
    private final UserBlockRepository repository;
    private final UserLockService users;
    private final FriendRequestService friends;
    public UserBlockService(UserBlockRepository repository, UserLockService users, FriendRequestService friends) {
        this.repository = repository; this.users = users; this.friends = friends;
    }
    private void validate(Long viewer, Long target) {
        if (target == null || target < 1 || viewer.equals(target)) {
            throw new BadRequestException("Không thể chặn chính mình hoặc mã tài khoản không hợp lệ.");
        }
    }
    @Transactional
    public RelationshipDto block(Long viewer, Long target) {
        validate(viewer, target);
        var pair = users.lockActiveUsers(List.of(viewer, target));
        if (!repository.existsByBlockerIdAndBlockedId(viewer, target)) {
            repository.saveAndFlush(new UserBlock(pair.get(viewer), pair.get(target), Instant.now()));
        }
        friends.invalidateForBlock(viewer, target);
        return friends.getRelationship(viewer, target);
    }
    @Transactional
    public void unblock(Long viewer, Long target) {
        validate(viewer, target);
        // Match the same order as block/send/accept; target may have been suspended since blocking.
        users.lockUser(Math.min(viewer, target), viewer.equals(Math.min(viewer, target)));
        users.lockUser(Math.max(viewer, target), viewer.equals(Math.max(viewer, target)));
        repository.findByBlockerIdAndBlockedId(viewer, target).ifPresent(repository::delete);
    }
    @Transactional(readOnly = true)
    public Page<BlockedUserDto> list(Long viewer, int page, int size) {
        if (page < 0 || page > 10000 || size < 1 || size > 50) {
            throw new BadRequestException("Trang phải từ 0 đến 10000; số tài khoản mỗi trang từ 1 đến 50.");
        }
        return repository.blockedUsers(viewer, PageRequest.of(page, size));
    }
}
