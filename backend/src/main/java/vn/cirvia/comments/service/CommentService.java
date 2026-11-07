package vn.cirvia.comments.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.dto.CommentResponseDto;
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.common.exception.BadRequestException;
import vn.cirvia.common.exception.ForbiddenException;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;

import java.time.Instant;
import java.util.List;
import java.util.stream.Collectors;

@Service
public class CommentService {

    private final CommentRepository commentRepository;
    private final PostRepository postRepository;
    private final UserRepository userRepository;

    public CommentService(CommentRepository commentRepository,
                          PostRepository postRepository,
                          UserRepository userRepository) {
        this.commentRepository = commentRepository;
        this.postRepository = postRepository;
        this.userRepository = userRepository;
    }

    @Transactional(readOnly = true)
    public List<CommentResponseDto> getCommentsByPostId(Long postId) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));

        List<Comment> comments = commentRepository.findByPostIdAndVisibilityOrderByCreatedAtAsc(postId, PostVisibility.PUBLISHED);
        Long postAuthorId = post.getAuthor().getId();

        return comments.stream()
                .map(comment -> CommentResponseDto.fromEntity(comment, postAuthorId))
                .collect(Collectors.toList());
    }

    @Transactional
    public CommentResponseDto createComment(Long authorId, Long postId, CreateCommentRequest request) {
        Post post = postRepository.findByIdAndVisibility(postId, PostVisibility.PUBLISHED)
                .orElseThrow(() -> new ResourceNotFoundException("Bài viết không tồn tại"));

        User author = userRepository.findById(authorId)
                .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));

        Comment parentComment = null;
        if (request.getParentCommentId() != null) {
            Comment target = commentRepository.findById(request.getParentCommentId())
                    .orElseThrow(() -> new ResourceNotFoundException("Bình luận cha không tồn tại"));

            if (target.getVisibility() == PostVisibility.DELETED) {
                throw new BadRequestException("Không thể trả lời bình luận đã bị xóa");
            }

            if (!target.getPost().getId().equals(postId)) {
                throw new BadRequestException("Bình luận cha không thuộc bài viết này");
            }

            // Enforce one-level rule: If target is already a reply, use its parent (flatten to level 1)
            parentComment = target.getParentComment() != null ? target.getParentComment() : target;
        }

        Comment comment = new Comment(
                post,
                author,
                request.getText().trim(),
                parentComment
        );

        Comment saved = commentRepository.save(comment);
        return CommentResponseDto.fromEntity(saved, post.getAuthor().getId());
    }

    @Transactional
    public void deleteComment(Long postId, Long commentId, Long requestingUserId) {
        Comment comment = commentRepository.findById(commentId)
                .orElseThrow(() -> new ResourceNotFoundException("Bình luận không tồn tại"));

        if (comment.getVisibility() == PostVisibility.DELETED) {
            throw new ResourceNotFoundException("Bình luận không tồn tại hoặc đã bị xóa");
        }

        if (!comment.getPost().getId().equals(postId)) {
            throw new BadRequestException("Bình luận không thuộc bài viết này");
        }

        if (!comment.getAuthor().getId().equals(requestingUserId)) {
            throw new ForbiddenException("Bạn không có quyền xóa bình luận này");
        }

        Instant now = Instant.now();
        comment.setVisibility(PostVisibility.DELETED);
        comment.setDeletedAt(now);
        commentRepository.save(comment);

        // Soft-delete direct replies so orphaned replies do not remain visible without their parent context
        List<Comment> replies = commentRepository.findRepliesByParentIdAndVisibility(commentId, PostVisibility.PUBLISHED);
        for (Comment reply : replies) {
            reply.setVisibility(PostVisibility.DELETED);
            reply.setDeletedAt(now);
            commentRepository.save(reply);
        }
    }

    @Transactional(readOnly = true)
    public long getCommentCount(Long postId) {
        return commentRepository.countByPostIdAndVisibility(postId, PostVisibility.PUBLISHED);
    }
}
