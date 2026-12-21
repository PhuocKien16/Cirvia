import '../../../user_search/domain/models/user_search_model.dart';

enum RelationshipState {
  notFriends,
  requestSent,
  requestReceived,
  friends,
  unavailable
}

enum FriendRequestAction { accept, reject, cancel }

class RelationshipModel {
  final int userId;
  final RelationshipState state;
  final int? requestId;
  final int? version;
  final bool blockedByMe;
  const RelationshipModel(
      {required this.userId,
      required this.state,
      this.requestId,
      this.version,
      this.blockedByMe = false});
}

class FriendRequestModel {
  final int id;
  final int version;
  final UserSearchModel requester;
  final UserSearchModel addressee;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FriendRequestModel(
      {required this.id,
      required this.version,
      required this.requester,
      required this.addressee,
      required this.createdAt,
      required this.updatedAt});
}
