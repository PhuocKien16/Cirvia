package vn.cirvia.moderation;

import java.time.Instant;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.comments.service.CommentModerationSourceService;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.posts.service.PostModerationSourceService;
import vn.cirvia.users.entity.User;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ModerationSourceAvailabilityTest {
    @Test void deletionTimestampIsRecognizedEvenIfVisibilityHasNotBeenUpdated() {
        var post=mock(Post.class);var author=mock(User.class);var repository=mock(PostRepository.class);
        when(post.getAuthor()).thenReturn(author);when(post.getVisibility()).thenReturn(PostVisibility.PUBLISHED);
        when(post.getDeletedAt()).thenReturn(Instant.now());when(repository.adminDetail(10L)).thenReturn(Optional.of(post));
        var source=new PostModerationSourceService(repository).snapshot(10).orElseThrow();
        assertEquals(ModerationContent.Availability.DELETED,source.availability());assertFalse(source.available());assertNull(source.text());
    }
    @Test void deletedParentDoesNotClaimThatTheCommentItselfWasDeleted() {
        var post=mock(Post.class);var comment=mock(Comment.class);var author=mock(User.class);var repository=mock(CommentRepository.class);
        when(comment.getPost()).thenReturn(post);when(comment.getAuthor()).thenReturn(author);when(comment.getVisibility()).thenReturn(PostVisibility.PUBLISHED);
        when(post.getVisibility()).thenReturn(PostVisibility.DELETED);when(repository.findById(20L)).thenReturn(Optional.of(comment));
        var source=new CommentModerationSourceService(repository).snapshot(20).orElseThrow();
        assertEquals(PostVisibility.PUBLISHED,source.visibility());assertEquals(ModerationContent.Availability.PARENT_DELETED,source.availability());
        assertFalse(source.available());assertNull(source.text());
    }
}
