package vn.cirvia.stories.service;

import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.stories.entity.Story;
import vn.cirvia.stories.repository.StoryRepository;
import vn.cirvia.friends.service.FriendVisibilityService;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.service.UserService;

/** Public Story boundary used by Chat; never exposes storage or a foreign repository. */
@Service
public class StoryAccessService {
    private final StoryRepository stories;
    private final FriendVisibilityService friends;
    private final UserService users;
    private final StoryClock clock;
    public StoryAccessService(StoryRepository stories,FriendVisibilityService friends,UserService users,StoryClock clock) {
        this.stories=stories; this.friends=friends; this.users=users; this.clock=clock;
    }
    public boolean visible(long viewer,long owner) {
        var pair=users.findUsers(viewer==owner?List.of(viewer):List.of(viewer,owner));
        return pair.size()==(viewer==owner?1:2) && pair.stream().allMatch(u -> u.getStatus()==UserStatus.ACTIVE)
                && friends.canView(viewer,owner);
    }
    public boolean available(long viewer,Story row) {
        return row!=null && row.getDeletedAt()==null && row.getExpiresAt().isAfter(clock.now()) && visible(viewer,row.getAuthorId());
    }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public long owner(long id) { return stories.author(id).orElseThrow(StoryFailure::missing); }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Story require(long viewer,long id) {
        var row=stories.findById(id).orElseThrow(StoryFailure::missing);
        if (!available(viewer,row)) throw StoryFailure.missing();
        return row;
    }
    @Transactional(propagation=Propagation.MANDATORY)
    public void requireReply(long viewer,long owner,long id) {
        var row=stories.lock(id).orElseThrow(StoryFailure::missing);
        if (viewer==owner || row.getAuthorId()!=owner || !available(viewer,row)) throw StoryFailure.missing();
    }
}
