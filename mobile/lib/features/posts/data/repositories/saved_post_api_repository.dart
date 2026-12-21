import '../../../reactions/domain/reaction.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/models/bookmark_state.dart';
import '../../domain/models/post_model.dart';
import '../../domain/models/paginated_result.dart';
import '../../domain/repositories/saved_post_repository.dart';
import '../dto/post_dto.dart';
import '../mappers/post_mapper.dart';

class SavedPostApiRepository implements SavedPostRepository {
  final ApiClient _api;
  final ReactionReadObserver? reactions;
  SavedPostApiRepository(this._api, {this.reactions});
  @override
  Future<BookmarkState> setSaved(int postId, bool saved) async {
    final json = saved
        ? await _api.post('/posts/$postId/save')
        : await _api.delete('/posts/$postId/save');
    if (json is! Map<String, dynamic> ||
        json['postId'] != postId ||
        json['isSaved'] != saved ||
        json['canSave'] != true) {
      throw ApiException('Chưa xác nhận trạng thái lưu bài. Vui lòng làm mới.');
    }
    return BookmarkState(postId: postId, isSaved: saved, canSave: true);
  }

  @override
  Future<BookmarkState> readState(int postId) async {
    final json = await _api.get('/posts/$postId');
    if (json is! Map<String, dynamic> ||
        json['id'] != postId ||
        json['isSaved'] is! bool ||
        json['canSave'] is! bool) {
      throw ApiException('Không thể xác nhận trạng thái lưu bài.');
    }
    return BookmarkState(
        postId: postId,
        isSaved: json['isSaved'] as bool,
        canSave: json['canSave'] as bool);
  }

  @override
  Future<PaginatedResult<PostModel>> getSaved(
      {int page = 0, int size = 10}) async {
    final stamp = reactions?.beginRead();
    final json = await _api.get('/posts/saved?page=$page&size=$size');
    if (json is! Map<String, dynamic> ||
        json['content'] is! List ||
        json['totalElements'] is! int ||
        json['totalPages'] is! int ||
        json['number'] is! int) {
      throw ApiException('Danh sách đã lưu không hợp lệ. Vui lòng thử lại.');
    }
    try {
      final items = (json['content'] as List).map((v) {
        final row = v as Map<String, dynamic>;
        if (row['isSaved'] != true || row['canSave'] != true) {
          throw ApiException(
              'Bài đã lưu không còn khả dụng. Vui lòng làm mới.');
        }
        final model = PostMapper.toDomain(PostDto.fromJson(row));
        if (stamp != null) {
          reactions?.acceptRead(
              ReactionTarget(model.id), model.reactionSummary, stamp);
        }
        return model;
      }).toList();
      return PaginatedResult(
          items: items,
          totalElements: json['totalElements'] as int,
          totalPages: json['totalPages'] as int,
          currentPage: json['number'] as int);
    } on TypeError {
      throw ApiException(
          'Thông tin bài đã lưu không hợp lệ. Vui lòng thử lại.');
    }
  }
}
