package vn.cirvia.likes.service;

import java.util.*;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.likes.ReactionType;
import vn.cirvia.likes.dto.ReactionSummaryDto;
import vn.cirvia.likes.repository.ReactionRepository;

/** Compatibility facade: legacy counts/flags continue to mean LIKE only. */
@Service
public class LikeService {
    public record Summary(long count,boolean liked) { public static final Summary EMPTY=new Summary(0,false); }
    private final ReactionService reactions;
    private final ReactionRepository repository;
    public LikeService(ReactionService reactions,ReactionRepository repository) { this.reactions=reactions;this.repository=repository; }
    public long likePost(Long viewer,Long post) { return reactions.setLegacyLike(viewer,post); }
    public long unlikePost(Long viewer,Long post) { return reactions.removeLegacyLike(viewer,post); }
    @Transactional(readOnly=true)
    public long getLikeCount(Long post) { return repository.summaries(false,List.of(post),null).get(post).likeCount(); }
    @Transactional(readOnly=true)
    public boolean isPostLikedByUser(Long viewer,Long post) {
        return viewer!=null && repository.summaries(false,List.of(post),viewer).get(post).isLiked();
    }
    @Transactional(readOnly=true)
    public Map<Long,Summary> getSummaries(Collection<Long> posts,Long viewer) {
        return getReactionSummaries(posts,viewer).entrySet().stream().collect(Collectors.toMap(Map.Entry::getKey,
                e -> new Summary(e.getValue().likeCount(),e.getValue().isLiked())));
    }
    @Transactional(readOnly=true)
    public Map<Long,ReactionSummaryDto> getReactionSummaries(Collection<Long> posts,Long viewer) {
        return repository.summaries(false,posts,viewer);
    }
}
