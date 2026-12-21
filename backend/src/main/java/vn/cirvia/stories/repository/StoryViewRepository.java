package vn.cirvia.stories.repository;

import java.util.*;
import org.springframework.data.jpa.repository.*;
import vn.cirvia.stories.entity.StoryView;

public interface StoryViewRepository extends JpaRepository<StoryView,StoryView.Key> {
    boolean existsByStoryIdAndViewerId(long story,long viewer);
    long countByStoryId(long story);
    @Query("select v.storyId from StoryView v where v.viewerId=:viewer and v.storyId in :ids")
    List<Long> seen(long viewer,Collection<Long> ids);
    @Modifying @Query("delete from StoryView v where v.storyId=:story") void removeStory(long story);
}
