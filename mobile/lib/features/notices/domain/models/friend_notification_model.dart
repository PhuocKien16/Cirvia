import '../../../user_search/domain/models/user_search_model.dart';

enum FriendNotificationType { request, accepted }

class FriendNotificationModel {
  final int id, requestId, requestVersion;
  final FriendNotificationType type;
  final UserSearchModel actor;
  final bool actionable;
  final DateTime createdAt;
  final DateTime? readAt;
  const FriendNotificationModel(
      {required this.id,
      required this.requestId,
      required this.requestVersion,
      required this.type,
      required this.actor,
      required this.actionable,
      required this.createdAt,
      this.readAt});
}
