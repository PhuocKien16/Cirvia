import '../../../posts/domain/models/paginated_result.dart';
import '../models/friend_request_model.dart';

abstract class FriendRequestRepository {
  Future<FriendRequestModel> getIncomingRequest(int requestId);
  Future<RelationshipModel> getRelationship(int userId);
  Future<RelationshipModel> sendRequest(int receiverId);
  Future<RelationshipModel> respond(
      int requestId, int version, FriendRequestAction action);
  Future<PaginatedResult<FriendRequestModel>> getRequests(
      {required bool incoming, int page = 0, int size = 20});
}
