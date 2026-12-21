import '../../../../core/network/api_client.dart';
import '../../../friend_requests/data/dto/friend_request_dto.dart';
import '../../../friend_requests/data/mappers/friend_request_mapper.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../domain/models/blocked_user_model.dart';
import '../../domain/repositories/blocking_repository.dart';

class BlockingApiRepository implements BlockingRepository {
  final ApiClient _api;
  BlockingApiRepository(this._api);
  RelationshipModel _relationship(dynamic response) {
    try {
      return FriendRequestMapper.relationship(
          RelationshipDto.fromJson(response as Map<String, dynamic>));
    } on TypeError {
      throw ApiException(
          'Trạng thái tài khoản không hợp lệ. Vui lòng làm mới.');
    }
  }

  @override
  Future<RelationshipModel> block(int userId) async =>
      _relationship(await _api.post('/users/$userId/block'));
  @override
  Future<RelationshipModel> unblock(int userId) async {
    await _api.delete('/users/$userId/block');
    try {
      return _relationship(await _api.get('/friends/relationship/$userId'));
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      // DELETE confirmed that our direction was removed; a suspended/unavailable target has no readable relationship.
      return RelationshipModel(
          userId: userId, state: RelationshipState.unavailable);
    }
  }

  @override
  Future<PaginatedResult<BlockedUserModel>> getBlocked(
      {int page = 0, int size = 20}) async {
    final response = await _api.get('/users/me/blocked?page=$page&size=$size');
    try {
      final data = response as Map<String, dynamic>;
      return PaginatedResult(
          items: (data['content'] as List).map((item) {
            final row = item as Map<String, dynamic>;
            final id = row['userId'] as int;
            if (id < 1) throw const FormatException('Invalid user id');
            return BlockedUserModel(
                userId: id,
                displayName: row['displayName'] as String,
                avatarId: row['avatarId'] as String?,
                blockedAt: DateTime.parse(row['blockedAt'] as String));
          }).toList(),
          totalElements: data['totalElements'] as int,
          totalPages: data['totalPages'] as int,
          currentPage: data['number'] as int);
    } on TypeError {
      throw ApiException(
          'Danh sách tài khoản đã chặn không hợp lệ. Vui lòng thử lại.');
    } on FormatException {
      throw ApiException(
          'Thông tin tài khoản đã chặn không hợp lệ. Vui lòng thử lại.');
    }
  }
}
