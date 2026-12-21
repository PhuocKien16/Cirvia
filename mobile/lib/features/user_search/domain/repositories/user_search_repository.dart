import '../../../posts/domain/models/paginated_result.dart';
import '../models/user_search_model.dart';

abstract class UserSearchRepository {
  Future<PaginatedResult<UserSearchModel>> searchUsers(String query,
      {int page = 0, int size = 20});
}
