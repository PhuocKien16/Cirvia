import '../models/bookmark_state.dart';
import '../models/post_model.dart';
import '../models/paginated_result.dart';

abstract class SavedPostRepository {
  Future<BookmarkState> setSaved(int postId, bool saved);
  Future<BookmarkState> readState(int postId);
  Future<PaginatedResult<PostModel>> getSaved({int page = 0, int size = 10});
}
