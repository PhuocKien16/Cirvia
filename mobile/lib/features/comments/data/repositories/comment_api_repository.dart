import '../../../reactions/domain/reaction.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/models/comment_model.dart';
import '../../domain/repositories/comment_repository.dart';
import '../dto/comment_dto.dart';
import '../mappers/comment_mapper.dart';

class CommentApiRepository implements CommentRepository {
  final ApiClient _apiClient;

  final ReactionReadObserver? reactions;
  CommentApiRepository(this._apiClient, {this.reactions});
  CommentModel _comment(dynamic value, ReactionReadStamp? stamp) {
    final model = CommentMapper.toDomain(
        CommentDto.fromJson(value as Map<String, dynamic>));
    if (stamp != null) {
      reactions?.acceptRead(
          ReactionTarget(model.postId, model.id), model.reactionSummary, stamp);
    }
    return model;
  }

  @override
  Future<List<CommentModel>> getComments(int postId) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.get('/posts/$postId/comments');
    if (response == null) return [];
    final list = response as List<dynamic>;
    return list.map((item) {
      return _comment(item, stamp);
    }).toList();
  }

  @override
  Future<CommentModel> createComment({
    required int postId,
    required String text,
    int? parentCommentId,
  }) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.post(
      '/posts/$postId/comments',
      body: {
        'text': text,
        'parentCommentId': parentCommentId,
      },
    );
    return _comment(response, stamp);
  }

  @override
  Future<void> deleteComment({
    required int postId,
    required int commentId,
  }) async {
    await _apiClient.delete('/posts/$postId/comments/$commentId');
  }
}
