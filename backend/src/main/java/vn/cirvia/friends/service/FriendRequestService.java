package vn.cirvia.friends.service;

import org.springframework.data.domain.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.*;
import vn.cirvia.friends.dto.*;
import vn.cirvia.friends.entity.*;
import vn.cirvia.friends.repository.FriendshipRepository;
import vn.cirvia.users.dto.UserSearchDto;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.service.UserService;
import vn.cirvia.notifications.service.FriendNotificationService;
import vn.cirvia.blocking.service.BlockPolicyService;
import java.time.Instant;
import java.util.Locale;
import static vn.cirvia.friends.dto.RelationshipDto.State.*;

@Service
public class FriendRequestService {
    private final FriendshipRepository repository;
    private final UserService users;
    private final FriendNotificationService notifications;
    private final BlockPolicyService blocks;
    private final FriendVisibilityService visibility;
    public FriendRequestService(FriendshipRepository repository, UserService users, FriendNotificationService notifications,
                                BlockPolicyService blocks, FriendVisibilityService visibility) {
        this.repository = repository;
        this.users = users;
        this.notifications = notifications;
        this.blocks = blocks;
        this.visibility = visibility;
    }

    private void validatePair(Long viewer, Long target) {
        if (target == null || target < 1 || viewer.equals(target)) {
            throw new BadRequestException("Không thể gửi lời mời cho chính mình hoặc mã người dùng không hợp lệ.");
        }
    }

    /** Current locking read, after the caller has locked both User rows in increasing ID order. */
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void requireAcceptedForChat(Long viewer, Long target) {
        if (repository.findLockedPair(Math.min(viewer, target), Math.max(viewer, target))
                .filter(row -> row.getStatus() == FriendshipStatus.ACCEPTED).isEmpty()) {
            throw new ForbiddenException("Chỉ bạn bè đã chấp nhận mới được gửi tin nhắn.");
        }
    }

    @Transactional(readOnly = true)
    public java.util.Set<Long> acceptedTargets(Long viewer, java.util.Collection<Long> targets) {
        return targets.isEmpty() ? java.util.Set.of() : new java.util.HashSet<>(repository.acceptedTargets(viewer, targets));
    }

    @Transactional
    public RelationshipDto send(Long viewer, Long target) {
        validatePair(viewer, target);
        Long low = Math.min(viewer, target), high = Math.max(viewer, target);
        User lowUser = users.lockActiveUser(low);
        User highUser = users.lockActiveUser(high);
        blocks.requireInteraction(viewer, target);
        Friendship row = repository.findLockedPair(low, high).orElseGet(Friendship::new);
        if (row.getStatus() == FriendshipStatus.PENDING || row.getStatus() == FriendshipStatus.ACCEPTED) {
            throw new ConflictException("Lời mời đã tồn tại hoặc hai bạn đã là bạn bè. Vui lòng làm mới.");
        }
        Instant now = Instant.now();
        row.setUserLowId(low);
        row.setUserHighId(high);
        row.setRequester(viewer.equals(low) ? lowUser : highUser);
        row.setAddressee(target.equals(low) ? lowUser : highUser);
        row.setStatus(FriendshipStatus.PENDING);
        if (row.getCreatedAt() == null) row.setCreatedAt(now);
        row.setUpdatedAt(now);
        row.setRespondedAt(null);
        repository.saveAndFlush(row);
        notifications.requested(row);
        return relationship(row, viewer, target);
    }

    @Transactional
    public RelationshipDto respond(Long viewer, Long requestId, Long version, FriendshipStatus action) {
        if (requestId == null || requestId < 1 || version == null || version < 0) {
            throw new BadRequestException("Mã lời mời hoặc phiên bản không hợp lệ.");
        }
        // Read only IDs first: do not cache a mutable entity before waiting for user locks.
        var pair = repository.findParticipants(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy lời mời."));
        if (!viewer.equals(pair.getRequesterId()) && !viewer.equals(pair.getAddresseeId())) {
            throw new ResourceNotFoundException("Không tìm thấy lời mời.");
        }
        users.lockActiveUser(Math.min(pair.getRequesterId(), pair.getAddresseeId()));
        users.lockActiveUser(Math.max(pair.getRequesterId(), pair.getAddresseeId()));
        Friendship row = repository.findLockedById(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy lời mời."));
        boolean cancel = action == FriendshipStatus.CANCELED;
        Long authorizedId = cancel ? row.getRequester().getId() : row.getAddressee().getId();
        if (!viewer.equals(authorizedId)) {
            throw new ForbiddenException(cancel ? "Chỉ người gửi được hủy lời mời." : "Chỉ người nhận được phản hồi lời mời.");
        }
        if (row.getStatus() != FriendshipStatus.PENDING || !version.equals(row.getVersion())) {
            throw new ConflictException("Lời mời đã thay đổi. Vui lòng làm mới trước khi thao tác.");
        }
        if (action != FriendshipStatus.ACCEPTED && action != FriendshipStatus.REJECTED && !cancel) {
            throw new BadRequestException("Thao tác lời mời không hợp lệ.");
        }
        blocks.requireInteraction(viewer, viewer.equals(row.getRequester().getId())
                ? row.getAddressee().getId() : row.getRequester().getId());
        row.setStatus(action);
        row.setUpdatedAt(Instant.now());
        row.setRespondedAt(row.getUpdatedAt());
        repository.flush();
        notifications.resolved(row, version);
        Long other = viewer.equals(row.getRequester().getId()) ? row.getAddressee().getId() : row.getRequester().getId();
        return relationship(row, viewer, other);
    }

    @Transactional(readOnly = true)
    public RelationshipDto getRelationship(Long viewer, Long target) {
        validatePair(viewer, target);
        if (blocks.restricted(viewer, target)) {
            return new RelationshipDto(target, UNAVAILABLE, null, null, blocks.blockedByMe(viewer, target));
        }
        users.findPublicUser(target);
        return repository.findByUserLowIdAndUserHighId(Math.min(viewer, target), Math.max(viewer, target))
                .map(row -> relationship(row, viewer, target))
                .orElseGet(() -> new RelationshipDto(target, NOT_FRIENDS, null, null));
    }

    @Transactional(readOnly = true)
    public Page<FriendRequestDto> pending(Long viewer, boolean incoming, int page, int size) {
        if (page < 0 || page > 10000 || size < 1 || size > 50) {
            throw new BadRequestException("Trang phải từ 0 đến 10000; số lời mời mỗi trang từ 1 đến 50.");
        }
        return repository.findPending(viewer, incoming, FriendshipStatus.PENDING, UserStatus.ACTIVE, PageRequest.of(page, size))
                .map(row -> new FriendRequestDto(row.getId(), row.getVersion(), publicUser(row.getRequester()),
                        publicUser(row.getAddressee()), row.getStatus(), row.getCreatedAt(), row.getUpdatedAt(), row.getRespondedAt()));
    }

    @Transactional(readOnly = true)
    public FriendRequestDto incomingRequest(Long viewer, Long id) {
        Friendship row = repository.findById(id)
                .filter(f -> f.getAddressee().getId().equals(viewer))
                .filter(f -> f.getRequester().getStatus() == UserStatus.ACTIVE)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy lời mời."));
        blocks.requireProfileAccess(viewer, row.getRequester().getId());
        if (row.getStatus() != FriendshipStatus.PENDING) {
            throw new ConflictException("Lời mời đã được xử lý hoặc thu hồi. Vui lòng làm mới.");
        }
        return new FriendRequestDto(row.getId(), row.getVersion(), publicUser(row.getRequester()),
                publicUser(row.getAddressee()), row.getStatus(), row.getCreatedAt(), row.getUpdatedAt(), row.getRespondedAt());
    }

    @Transactional(readOnly = true)
    public FriendsPageDto friends(Long viewer, String query, int page, int size) {
        return friendsOf(viewer, viewer, query, page, size);
    }

    @Transactional(readOnly = true)
    public FriendsPageDto friendsOf(Long viewer, Long owner, String query, int page, int size) {
        users.findPublicUser(owner);
        blocks.requireProfileAccess(viewer, owner);
        visibility.requireAccess(viewer, owner);
        if (page < 0 || page > 10000 || size < 1 || size > 50) {
            throw new BadRequestException("Trang phải từ 0 đến 10000; số bạn bè mỗi trang từ 1 đến 50.");
        }
        String keyword = query == null ? "" : query.strip();
        if (!keyword.isEmpty() && (keyword.length() < 2 || keyword.length() > 50)) {
            throw new BadRequestException("Từ khóa tìm kiếm phải từ 2 đến 50 ký tự.");
        }
        String pattern = "%" + keyword.toLowerCase(Locale.ROOT)
                .replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%";
        var result = repository.findAccepted(owner, viewer, pattern, FriendshipStatus.ACCEPTED, UserStatus.ACTIVE, PageRequest.of(page, size));
        long total = keyword.isEmpty() ? result.getTotalElements()
                : repository.countAccepted(owner, viewer, FriendshipStatus.ACCEPTED, UserStatus.ACTIVE);
        return FriendsPageDto.from(result, total);
    }

    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void invalidateForBlock(Long viewer, Long target) {
        // Caller already holds the same ordered User locks used by send/respond.
        var candidate = repository.findLockedPair(Math.min(viewer, target), Math.max(viewer, target));
        if (candidate.isEmpty()) return;
        var row = candidate.get();
        var before = row.getStatus();
        if (before != FriendshipStatus.PENDING && before != FriendshipStatus.ACCEPTED) return;
        Long requestVersion = row.getVersion();
        row.setUpdatedAt(Instant.now());
        if (before == FriendshipStatus.PENDING) {
            row.setStatus(FriendshipStatus.CANCELED);
            row.setRespondedAt(row.getUpdatedAt());
        } else {
            row.setStatus(FriendshipStatus.REMOVED);
        }
        repository.flush();
        if (before == FriendshipStatus.PENDING) notifications.resolved(row, requestVersion);
    }

    @Transactional
    public RelationshipDto unfriend(Long viewer, Long target, Long version) {
        validatePair(viewer, target);
        if (version == null || version < 0) throw new BadRequestException("Phiên bản quan hệ không hợp lệ.");
        Long low = Math.min(viewer, target), high = Math.max(viewer, target);
        users.lockActiveUser(low);
        users.lockActiveUser(high);
        Friendship row = repository.findLockedPair(low, high)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy quan hệ bạn bè."));
        if (row.getStatus() != FriendshipStatus.ACCEPTED || !version.equals(row.getVersion())) {
            throw new ConflictException("Quan hệ bạn bè đã thay đổi. Vui lòng làm mới trước khi thao tác.");
        }
        row.setStatus(FriendshipStatus.REMOVED);
        row.setUpdatedAt(Instant.now());
        // Preserve the previous acceptance time; this is a retained relationship, not a canceled invitation.
        repository.flush();
        return relationship(row, viewer, target);
    }

    private UserSearchDto publicUser(User user) {
        return new UserSearchDto(user.getId(), user.getDisplayName(), user.getBio(), user.getAvatarId());
    }

    private RelationshipDto relationship(Friendship row, Long viewer, Long target) {
        if (row.getStatus() == FriendshipStatus.ACCEPTED) return new RelationshipDto(target, FRIENDS, null, row.getVersion());
        if (row.getStatus() == FriendshipStatus.PENDING) {
            return new RelationshipDto(target, viewer.equals(row.getRequester().getId()) ? REQUEST_SENT : REQUEST_RECEIVED,
                    row.getId(), row.getVersion());
        }
        return new RelationshipDto(target, NOT_FRIENDS, null, null);
    }
}
