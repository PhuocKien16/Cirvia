package vn.cirvia.notifications.service;

import java.time.Instant;
import org.springframework.data.domain.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.common.exception.*;
import vn.cirvia.friends.entity.*;
import vn.cirvia.notifications.dto.FriendNotificationDto;
import vn.cirvia.notifications.entity.FriendNotification;
import vn.cirvia.notifications.entity.FriendNotification.Type;
import vn.cirvia.notifications.repository.FriendNotificationRepository;
import vn.cirvia.users.dto.UserSearchDto;
import vn.cirvia.users.entity.UserStatus;

@Service
public class FriendNotificationService {
    private final FriendNotificationRepository repository;
    private final org.springframework.context.ApplicationEventPublisher events;
    private final vn.cirvia.blocking.service.BlockPolicyService blocks;
    public FriendNotificationService(FriendNotificationRepository repository,org.springframework.context.ApplicationEventPublisher events,vn.cirvia.blocking.service.BlockPolicyService blocks) { this.repository = repository;this.events=events;this.blocks=blocks; }
    @Transactional(readOnly=true) public boolean availableForPush(long viewer,long id,boolean unread){return repository.findById(id).filter(n->n.getRecipient().getId()==viewer&&n.getActor().getStatus()==UserStatus.ACTIVE&&(!unread||n.getReadAt()==null)&&!blocks.restricted(viewer,n.getActor().getId())).filter(n->n.getType()==Type.FRIEND_REQUEST?n.getFriendship().getStatus()==FriendshipStatus.PENDING&&n.getFriendship().getVersion().equals(n.getRequestVersion()):n.getFriendship().getStatus()==FriendshipStatus.ACCEPTED).isPresent();}

    // Called inside the friendship transaction after its version has been flushed.
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void requested(Friendship row) {
        var notification=repository.save(new FriendNotification(row.getAddressee(), row.getRequester(), row,
                row.getVersion(), Type.FRIEND_REQUEST, row.getUpdatedAt()));
        events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.Friend(notification.getId(),row.getAddressee().getId(),row.getRequester().getId()));
    }

    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.MANDATORY)
    public void resolved(Friendship row, Long requestVersion) {
        repository.resolveRequest(row.getId(), requestVersion, Type.FRIEND_REQUEST, row.getUpdatedAt());
        if (row.getStatus() == FriendshipStatus.ACCEPTED) {
            var notification=repository.save(new FriendNotification(row.getRequester(), row.getAddressee(), row,
                    requestVersion, Type.FRIEND_ACCEPTED, row.getUpdatedAt()));
            events.publishEvent(new vn.cirvia.notifications.event.NotificationEvent.Friend(notification.getId(),row.getRequester().getId(),row.getAddressee().getId()));
        }
    }

    @Transactional(readOnly = true)
    public Page<FriendNotificationDto> inbox(Long viewer, int page, int size) {
        if (page < 0 || page > 10000 || size < 1 || size > 50) {
            throw new BadRequestException("Trang phải từ 0 đến 10000; số thông báo mỗi trang từ 1 đến 50.");
        }
        return repository.inbox(viewer, UserStatus.ACTIVE, PageRequest.of(page, size)).map(n -> {
            var actor = n.getActor();
            var request = n.getFriendship();
            boolean actionable = n.getType() == Type.FRIEND_REQUEST
                    && request.getStatus() == FriendshipStatus.PENDING
                    && request.getVersion().equals(n.getRequestVersion())
                    && request.getAddressee().getId().equals(viewer)
                    && request.getRequester().getId().equals(actor.getId())
                    && request.getRequester().getStatus() == UserStatus.ACTIVE
                    && request.getAddressee().getStatus() == UserStatus.ACTIVE;
            return new FriendNotificationDto(n.getId(), n.getType(),
                    new UserSearchDto(actor.getId(), actor.getDisplayName(), actor.getBio(), actor.getAvatarId()),
                    request.getId(), n.getRequestVersion(), actionable, n.getCreatedAt(), n.getReadAt());
        });
    }

    @Transactional(readOnly = true)
    public long unreadCount(Long viewer) {
        return repository.countByRecipientIdAndReadAtIsNullAndActorStatus(viewer, UserStatus.ACTIVE);
    }

    @Transactional
    public void markRead(Long viewer, Long id) {
        // Atomic, recipient-scoped and idempotent; no mutable entity read/overwrite race.
        if (repository.markRead(viewer, id, Instant.now()) == 0
                && !repository.existsByIdAndRecipientId(id, viewer)) {
            throw new ResourceNotFoundException("Không tìm thấy thông báo.");
        }
    }
}
