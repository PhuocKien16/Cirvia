import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../models/friend_model.dart';

abstract class FriendsRepository {
  Future<FriendsPage> getFriends(
      {int? ownerId, String query = '', int page = 0, int size = 20});
  Future<RelationshipModel> unfriend(int userId, int version);
}
