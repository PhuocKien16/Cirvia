import '../../domain/models/post_model.dart';
import '../dto/post_dto.dart';

class PostMapper {
  static PostModel toDomain(PostDto dto) {
    return PostModel(
      id: dto.id,
      visibility: dto.visibility,
      authorId: dto.authorId,
      authorDisplayName: dto.authorDisplayName,
      authorEmail: dto.authorEmail,
      authorAvatarId: dto.authorAvatarId,
      text: dto.text,
      imageUrl: dto.imageUrl,
      imageUrls: dto.imageUrls,
      locationName: dto.locationName,
      createdAt:
          dto.createdAt != null ? DateTime.tryParse(dto.createdAt!) : null,
      likeCount: dto.likeCount,
      commentCount: dto.commentCount,
      isLiked: dto.isLiked,
      isSaved: dto.isSaved,
      canSave: dto.canSave,
      reactionSummary: dto.reactionSummary,
    );
  }
}
