package vn.cirvia.comments.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.comments.dto.CommentResponseDto;
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.common.exception.ResourceNotFoundException;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;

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
            parentComment = commentRepository.findById(request.getParentCommentId()).orElse(null);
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

    @Transactional(readOnly = true)
    public long getCommentCount(Long postId) {
        return commentRepository.countByPostIdAndVisibility(postId, PostVisibility.PUBLISHED);
    }
}

