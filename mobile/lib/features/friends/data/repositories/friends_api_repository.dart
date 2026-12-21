import '../../../../core/network/api_client.dart';
import '../../../friend_requests/data/dto/friend_request_dto.dart';
import '../../../friend_requests/data/mappers/friend_request_mapper.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../domain/models/friend_model.dart';
import '../../domain/repositories/friends_repository.dart';
import '../dto/friend_dto.dart';
import '../mappers/friend_mapper.dart';

class FriendsApiRepository implements FriendsRepository {
  final ApiClient _api;
  FriendsApiRepository(this._api);
  @override
  Future<FriendsPage> getFriends(
      {int? ownerId, String query = '', int page = 0, int size = 20}) async {
    final endpoint = Uri(
            path: ownerId == null ? '/friends' : '/users/$ownerId/friends',
            queryParameters: {'q': query, 'page': '$page', 'size': '$size'})
        .toString();
    final json = await _api.get(endpoint);
    if (json is! Map<String, dynamic> ||
        json['content'] is! List ||
        json['totalElements'] is! int ||
        json['totalPages'] is! int ||
        json['number'] is! int ||
        json['totalFriends'] is! int) {
      throw ApiException(
          'Phản hồi danh sách bạn bè không hợp lệ. Vui lòng thử lại.');
    }
    try {
      return FriendsPage(
          items: (json['content'] as List)
              .map((item) => FriendMapper.toDomain(
                  FriendDto.fromJson(item as Map<String, dynamic>)))
              .toList(),
          totalElements: json['totalElements'] as int,
          totalPages: json['totalPages'] as int,
          currentPage: json['number'] as int,
          totalFriends: json['totalFriends'] as int);
    } on TypeError {
      throw ApiException('Thông tin bạn bè không hợp lệ. Vui lòng thử lại.');
    } on FormatException {
      throw ApiException('Thời gian kết bạn không hợp lệ. Vui lòng thử lại.');
    }
  }

  @override
  Future<RelationshipModel> unfriend(int userId, int version) async {
    final json = await _api.delete('/friends/$userId?version=$version');
    try {
      final result = FriendRequestMapper.relationship(
          RelationshipDto.fromJson(json as Map<String, dynamic>));
      if (result.userId != userId ||
          result.state != RelationshipState.notFriends) {
        throw ApiException(
            'Chưa xác nhận hủy kết bạn. Vui lòng làm mới trạng thái.');
      }
      return result;
    } on TypeError {
      throw ApiException(
          'Phản hồi hủy kết bạn không hợp lệ. Vui lòng làm mới.');
    }
  }
}
