import '../../../../core/network/api_client.dart' show ApiException;
import '../../domain/models/friend_model.dart';
import '../dto/friend_dto.dart';

class FriendMapper {
  static FriendModel toDomain(FriendDto dto) {
    if (dto.userId < 1 || dto.version < 0) {
      throw ApiException('Thông tin bạn bè không hợp lệ. Vui lòng làm mới.');
    }
    return FriendModel(
        userId: dto.userId,
        displayName: dto.displayName,
        bio: dto.bio,
        avatarId: dto.avatarId,
        friendsSince: dto.friendsSince,
        version: dto.version);
  }
}
