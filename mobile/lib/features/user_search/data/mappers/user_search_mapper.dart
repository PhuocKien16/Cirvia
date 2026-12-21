import '../../domain/models/user_search_model.dart';
import '../dto/user_search_dto.dart';

class UserSearchMapper {
  static UserSearchModel toDomain(UserSearchDto dto) => UserSearchModel(
        id: dto.id,
        displayName: dto.displayName,
        bio: dto.bio,
        avatarId: dto.avatarId,
      );
}
