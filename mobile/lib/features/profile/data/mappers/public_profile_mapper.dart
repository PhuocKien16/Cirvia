import '../../domain/models/public_profile_model.dart';
import '../dto/public_profile_dto.dart';

class PublicProfileMapper {
  static PublicProfileModel toDomain(PublicProfileDto dto) {
    DateTime? parsedCreatedAt;
    if (dto.createdAt != null && dto.createdAt!.isNotEmpty) {
      parsedCreatedAt = DateTime.tryParse(dto.createdAt!);
    }

    return PublicProfileModel(
      id: dto.id,
      displayName: dto.displayName,
      bio: dto.bio,
      avatarId: dto.avatarId,
      createdAt: parsedCreatedAt,
      totalPostCount: dto.totalPostCount,
      friendsCount: dto.friendsCount,
    );
  }
}
