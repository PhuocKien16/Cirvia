import '../../../../core/network/api_client.dart' show ApiException;
import '../../../user_search/data/dto/user_search_dto.dart';
import '../../../user_search/data/mappers/user_search_mapper.dart';
import '../../domain/models/friend_request_model.dart';
import '../dto/friend_request_dto.dart';

class FriendRequestMapper {
  static RelationshipModel relationship(RelationshipDto dto) {
    final state = switch (dto.state) {
      'NOT_FRIENDS' => RelationshipState.notFriends,
      'REQUEST_SENT' => RelationshipState.requestSent,
      'REQUEST_RECEIVED' => RelationshipState.requestReceived,
      'FRIENDS' => RelationshipState.friends,
      'UNAVAILABLE' => RelationshipState.unavailable,
      _ => throw ApiException(
          'Trạng thái quan hệ không hợp lệ. Vui lòng thử lại.'),
    };
    if ((state == RelationshipState.requestSent ||
            state == RelationshipState.requestReceived) &&
        (dto.requestId == null ||
            dto.version == null ||
            dto.requestId! < 1 ||
            dto.version! < 0)) {
      throw ApiException('Lời mời thiếu thông tin xác nhận. Vui lòng làm mới.');
    }
    if (state == RelationshipState.friends &&
        (dto.version == null || dto.version! < 0)) {
      throw ApiException(
          'Quan hệ bạn bè thiếu phiên bản xác nhận. Vui lòng làm mới.');
    }
    return RelationshipModel(
        userId: dto.userId,
        state: state,
        requestId: dto.requestId,
        version: dto.version,
        blockedByMe: dto.blockedByMe);
  }

  static FriendRequestModel request(FriendRequestDto dto) {
    if (dto.status != 'PENDING' || dto.id < 1 || dto.version < 0) {
      throw ApiException(
          'Phản hồi lời mời đang chờ không hợp lệ. Vui lòng làm mới.');
    }
    return FriendRequestModel(
        id: dto.id,
        version: dto.version,
        requester:
            UserSearchMapper.toDomain(UserSearchDto.fromJson(dto.requester)),
        addressee:
            UserSearchMapper.toDomain(UserSearchDto.fromJson(dto.addressee)),
        createdAt: dto.createdAt,
        updatedAt: dto.updatedAt);
  }
}
