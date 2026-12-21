import '../../domain/models/comment_model.dart';
import '../dto/comment_dto.dart';

class CommentMapper {
  static CommentModel toDomain(CommentDto dto) {
    return CommentModel(
      id: dto.id,
      postId: dto.postId,
      authorId: dto.authorId,
      authorDisplayName: dto.authorDisplayName,
      authorAvatarId: dto.authorAvatarId,
      text: dto.text,
      parentCommentId: dto.parentCommentId,
      createdAt:
          dto.createdAt != null ? DateTime.tryParse(dto.createdAt!) : null,
      isAuthor: dto.isAuthor,
      reactionSummary: dto.reactionSummary,
    );
  }
}
