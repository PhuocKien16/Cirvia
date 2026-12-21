package vn.cirvia.friends.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.blocking.service.BlockPolicyService;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.friends.entity.FriendshipStatus;
import vn.cirvia.friends.repository.FriendshipRepository;
import vn.cirvia.users.entity.UserStatus;

@Service
@Transactional(readOnly = true)
public class FriendVisibilityService {
    private final FriendshipRepository repository;
    private final BlockPolicyService blocks;
    public FriendVisibilityService(FriendshipRepository repository, BlockPolicyService blocks) {
        this.repository = repository;
        this.blocks = blocks;
    }
    public boolean canView(Long viewer, Long owner) {
        return viewer.equals(owner) || (!blocks.restricted(viewer, owner)
                && repository.existsByUserLowIdAndUserHighIdAndStatus(
                    Math.min(viewer, owner), Math.max(viewer, owner), FriendshipStatus.ACCEPTED));
    }
    public void requireAccess(Long viewer, Long owner) {
        if (!canView(viewer, owner)) throw new ForbiddenException("Chỉ bạn bè mới có thể xem danh sách này.");
    }
    public Long visibleCount(Long viewer, Long owner) {
        return canView(viewer, owner)
                ? repository.countAccepted(owner, viewer, FriendshipStatus.ACCEPTED, UserStatus.ACTIVE) : null;
    }
}
