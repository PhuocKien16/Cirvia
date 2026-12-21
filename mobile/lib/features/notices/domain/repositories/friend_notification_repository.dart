import '../../../posts/domain/models/paginated_result.dart';
import '../models/friend_notification_model.dart';

abstract class FriendNotificationRepository {
  Future<PaginatedResult<FriendNotificationModel>> getNotifications(
      {int page = 0, int size = 20});
  Future<int> unreadCount();
  Future<void> markRead(int id);
}
