package vn.cirvia.stories.entity;

import jakarta.persistence.*;
import java.io.Serializable;
import java.time.Instant;
import java.util.Objects;
import org.hibernate.annotations.JdbcType;
import vn.cirvia.chat.repository.UtcMicrosecondTimestampType;

@Entity @Table(name="story_views") @IdClass(StoryView.Key.class)
public class StoryView {
    @Id private Long storyId;
    @Id private Long viewerId;
    @JdbcType(UtcMicrosecondTimestampType.class)
    private Instant firstViewedAt;
    public StoryView() {}
    public StoryView(long story,long viewer,Instant at) { storyId=story; viewerId=viewer; firstViewedAt=at; }
    public Long getStoryId() { return storyId; }
    public Long getViewerId() { return viewerId; }
    public Instant getFirstViewedAt() { return firstViewedAt; }
    public static class Key implements Serializable {
        public Long storyId,viewerId;
        public Key() {}
        public Key(Long story,Long viewer) { storyId=story; viewerId=viewer; }
        @Override public boolean equals(Object other) { return other instanceof Key key && Objects.equals(storyId,key.storyId) && Objects.equals(viewerId,key.viewerId); }
        @Override public int hashCode() { return Objects.hash(storyId,viewerId); }
    }
}
