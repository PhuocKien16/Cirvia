package vn.cirvia.stories.service;

import java.nio.charset.StandardCharsets;
import java.time.*;
import java.util.*;
import java.util.stream.Collectors;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.chat.dto.ChatDtos.Result;
import vn.cirvia.chat.policy.ChatInput;
import vn.cirvia.stories.dto.StoryDtos.*;
import vn.cirvia.stories.entity.*;
import vn.cirvia.stories.repository.*;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.service.*;
import vn.cirvia.friends.service.FriendRequestService;
import vn.cirvia.blocking.service.BlockPolicyService;

@Service
@Transactional(isolation=Isolation.READ_COMMITTED)
public class StoryService {
    private final StoryRepository stories;
    private final StoryUploadRepository uploads;
    private final StoryViewRepository views;
    private final StoryAccessService access;
    private final StoryMediaService media;
    private final StoryClock clock;
    private final UserService users;
    private final UserLockService locks;
    private final FriendRequestService friends;
    private final BlockPolicyService blocks;
    public StoryService(StoryRepository stories,StoryUploadRepository uploads,StoryViewRepository views,StoryAccessService access,
                         StoryMediaService media,StoryClock clock,UserService users,UserLockService locks,FriendRequestService friends,BlockPolicyService blocks) {
        this.stories=stories; this.uploads=uploads; this.views=views; this.access=access; this.media=media;
        this.clock=clock; this.users=users; this.locks=locks; this.friends=friends; this.blocks=blocks;
    }
    public Result<Detail> publish(long viewer,PublishRequest input) {
        var key=ChatInput.key(input.clientStoryId()); String caption=input.caption();
        if (caption!=null) {
            if (caption.codePointCount(0,caption.length())>500) throw ChatInput.bad();
            caption=caption.isBlank()?null:ChatInput.text(caption,true);
        }
        media.lockOwner(viewer);
        var existing=stories.findByAuthorIdAndClientStoryId(viewer,key);
        if (existing.isPresent()) {
            var row=existing.get();
            if (!row.getUploadId().equals(input.uploadId()) || !Objects.equals(row.getCaption(),caption)) throw StoryMediaService.conflict();
            if (!access.available(viewer,row)) throw StoryFailure.missing();
            return new Result<>(dto(viewer,row),false);
        }
        var now=clock.now();
        if (stories.countByAuthorIdAndDeletedAtIsNullAndExpiresAtAfter(viewer,now)>=5) throw StoryFailure.quota();
        var upload=media.owned(viewer,input.uploadId(),true);
        if (!"READY".equals(upload.getUploadStatus()) || upload.getExpiresAt()==null || !upload.getExpiresAt().isAfter(now)) throw StoryMediaService.conflict();
        var row=new Story(); row.setAuthorId(viewer); row.setUploadId(upload.getId()); row.setClientStoryId(key); row.setCaption(caption);
        row.setCreatedAt(now); row.setExpiresAt(now.plus(Duration.ofHours(24))); stories.saveAndFlush(row);
        upload.setUploadStatus("ATTACHED"); upload.setAttachedAt(now); upload.setUpdatedAt(now); upload.setExpiresAt(null); uploads.flush();
        return new Result<>(dto(viewer,row),true);
    }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Detail detail(long viewer,long id) { return dto(viewer,access.require(viewer,id)); }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Detail preview(long viewer,long id) {
        var row=stories.findById(id).orElse(null);
        return access.available(viewer,row)?dto(viewer,row):null;
    }
    public void viewed(long viewer,long id) {
        long owner=access.owner(id); locks.lockActiveUsers(List.of(viewer,owner));
        var row=stories.lock(id).orElseThrow(StoryFailure::missing);
        if (!access.available(viewer,row)) throw StoryFailure.missing();
        if (viewer!=owner && !views.existsByStoryIdAndViewerId(id,viewer)) views.saveAndFlush(new StoryView(id,viewer,clock.now()));
    }
    public void delete(long viewer,long id) {
        media.lockOwner(viewer); var row=stories.lock(id).orElseThrow(StoryFailure::missing);
        if (row.getAuthorId()!=viewer) throw StoryFailure.missing();
        if (row.getDeletedAt()==null) row.setDeletedAt(clock.now());
    }
    @Transactional(readOnly=true,isolation=Isolation.READ_COMMITTED)
    public Feed feed(long viewer,String cursor,int limit) {
        if (limit<1 || limit>50 || !access.visible(viewer,viewer)) throw ChatInput.bad();
        Instant beforeAt=null; Long beforeId=null;
        if (cursor!=null) {
            try {
                if (cursor.length()>160) throw new IllegalArgumentException();
                var parts=new String(Base64.getUrlDecoder().decode(cursor),StandardCharsets.US_ASCII).split("#",-1);
                if (parts.length!=2) throw new IllegalArgumentException();
                beforeAt=Instant.parse(parts[0]); beforeId=Long.valueOf(parts[1]); if (beforeId<1) throw new IllegalArgumentException();
            } catch (RuntimeException error) { throw ChatInput.bad(); }
        }
        var now=clock.now(); var selected=new ArrayList<Long>(); String next=null;
        // Scan bounded Story candidates, then use public social services in batches. Never join another module's tables.
        for (int scan=0;scan<5;scan++) {
            var batch=stories.candidates(viewer,now,beforeAt,beforeId,PageRequest.of(0,100));
            if (batch.isEmpty()) { next=null; break; }
            var ids=batch.stream().map(StoryRepository.Candidate::getAuthorId).toList();
            var eligible=new HashSet<>(friends.acceptedTargets(viewer,ids)); eligible.removeAll(blocks.blockedUsers(viewer,ids));
            var active=users.findUsers(ids).stream().filter(u -> u.getStatus()==UserStatus.ACTIVE).map(User::getId).collect(Collectors.toSet());
            for (int i=0;i<batch.size();i++) {
                var candidate=batch.get(i); beforeAt=candidate.getLastAt(); beforeId=candidate.getLastId();
                if (eligible.contains(candidate.getAuthorId()) && active.contains(candidate.getAuthorId())) selected.add(candidate.getAuthorId());
                next=(i+1<batch.size() || batch.size()==100)?cursor(beforeAt,beforeId):null;
                if (selected.size()==limit) break;
            }
            if (selected.size()==limit || batch.size()<100) break;
        }
        var authors=new ArrayList<>(selected); authors.add(viewer);
        var people=users.findUsers(authors).stream().collect(Collectors.toMap(User::getId,u -> u));
        var rows=stories.active(authors,now); var ids=rows.stream().map(Story::getId).toList();
        var seen=ids.isEmpty()?Set.<Long>of():new HashSet<>(views.seen(viewer,ids));
        Map<Long,List<Ref>> refs=rows.stream().collect(Collectors.groupingBy(Story::getAuthorId,LinkedHashMap::new,
                Collectors.mapping(s -> new Ref(s.getId(),s.getCreatedAt(),s.getExpiresAt(),s.getAuthorId()==viewer || seen.contains(s.getId())),Collectors.toList())));
        return new Feed(clock.now(),new Group(author(people.get(viewer)),refs.getOrDefault(viewer,List.of())),
                selected.stream().map(id -> new Group(author(people.get(id)),refs.getOrDefault(id,List.of()))).filter(g -> !g.stories().isEmpty()).toList(),next);
    }
    private static String cursor(Instant at,long id) { return Base64.getUrlEncoder().withoutPadding().encodeToString((at+"#"+id).getBytes(StandardCharsets.US_ASCII)); }
    private Detail dto(long viewer,Story row) {
        var upload=uploads.findById(row.getUploadId()).orElseThrow(StoryFailure::missing);
        return new Detail(row.getId(),author(users.findById(row.getAuthorId())),row.getCaption(),row.getCreatedAt(),row.getExpiresAt(),clock.now(),
                viewer==row.getAuthorId() || views.existsByStoryIdAndViewerId(row.getId(),viewer),
                viewer==row.getAuthorId()?views.countByStoryId(row.getId()):null,StoryMediaService.media(upload,"/api/v1/stories/"+row.getId()+"/content"));
    }
    private static Author author(User user) { return new Author(user.getId(),user.getDisplayName(),user.getAvatarId()); }
}
