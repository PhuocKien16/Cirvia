import '../../../../core/network/api_client.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../../user_search/data/dto/user_search_dto.dart';
import '../../../user_search/data/mappers/user_search_mapper.dart';
import '../../domain/models/friend_notification_model.dart';
import '../../domain/repositories/friend_notification_repository.dart';

class FriendNotificationApiRepository implements FriendNotificationRepository {
  final ApiClient _api;
  FriendNotificationApiRepository(this._api);
  static const _path = '/friends/notifications';
  @override
  Future<PaginatedResult<FriendNotificationModel>> getNotifications(
      {int page = 0, int size = 20}) async {
    final response = await _api.get('$_path?page=$page&size=$size');
    try {
      final data = response as Map<String, dynamic>;
      return PaginatedResult(
          items: (data['content'] as List).map((item) {
            final n = item as Map<String, dynamic>;
            final type = switch (n['type']) {
              'FRIEND_REQUEST' => FriendNotificationType.request,
              'FRIEND_ACCEPTED' => FriendNotificationType.accepted,
              _ => throw const FormatException('Unknown notification type'),
            };
            final id = n['id'] as int,
                requestId = n['requestId'] as int,
                version = n['requestVersion'] as int;
            if (id < 1 || requestId < 1 || version < 0) {
              throw const FormatException('Invalid notification');
            }
            return FriendNotificationModel(
                id: id,
                requestId: requestId,
                requestVersion: version,
                type: type,
                actor: UserSearchMapper.toDomain(
                    UserSearchDto.fromJson(n['actor'] as Map<String, dynamic>)),
                actionable: n['actionable'] as bool,
                createdAt: DateTime.parse(n['createdAt'] as String),
                readAt: n['readAt'] == null
                    ? null
                    : DateTime.parse(n['readAt'] as String));
          }).toList(),
          totalElements: data['totalElements'] as int,
          totalPages: data['totalPages'] as int,
          currentPage: data['number'] as int);
    } on TypeError {
      throw ApiException('Dữ liệu thông báo không hợp lệ. Vui lòng thử lại.');
    } on FormatException {
      throw ApiException('Dữ liệu thông báo không hợp lệ. Vui lòng thử lại.');
    }
  }

  @override
  Future<int> unreadCount() async {
    final response = await _api.get('$_path/unread-count');
    if (response is! Map<String, dynamic> ||
        response['unreadCount'] is! int ||
        (response['unreadCount'] as int) < 0) {
      throw ApiException(
          'Số thông báo chưa đọc không hợp lệ. Vui lòng thử lại.');
    }
    return response['unreadCount'] as int;
  }

  @override
  Future<void> markRead(int id) async {
    await _api.post('$_path/$id/read');
  }
}
