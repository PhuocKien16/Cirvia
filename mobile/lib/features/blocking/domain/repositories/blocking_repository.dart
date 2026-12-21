import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../models/blocked_user_model.dart';

abstract class BlockingRepository {
  Future<RelationshipModel> block(int userId);
  Future<RelationshipModel> unblock(int userId);
  Future<PaginatedResult<BlockedUserModel>> getBlocked(
      {int page = 0, int size = 20});
}
