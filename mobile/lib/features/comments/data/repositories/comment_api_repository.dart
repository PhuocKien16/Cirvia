import '../../../../core/network/api_client.dart';
import '../../domain/models/comment_model.dart';
import '../../domain/repositories/comment_repository.dart';
import '../dto/comment_dto.dart';
import '../mappers/comment_mapper.dart';

class CommentApiRepository implements CommentRepository {
  final ApiClient _apiClient;

  CommentApiRepository(this._apiClient);

  @override
  Future<List<CommentModel>> getComments(int postId) async {
    final response = await _apiClient.get('/posts/$postId/comments');
    if (response == null) return [];
    final list = response as List<dynamic>;
    return list.map((item) {
      final dto = CommentDto.fromJson(item as Map<String, dynamic>);
      return CommentMapper.toDomain(dto);
    }).toList();
  }

  @override
  Future<CommentModel> createComment({
    required int postId,
    required String text,
    int? parentCommentId,
  }) async {
    final response = await _apiClient.post(
      '/posts/$postId/comments',
      body: {
        'text': text,
        'parentCommentId': parentCommentId,
      },
    );
    final dto = CommentDto.fromJson(response as Map<String, dynamic>);
    return CommentMapper.toDomain(dto);
  }

  @override
  Future<void> deleteComment({
    required int postId,
    required int commentId,
  }) async {
    await _apiClient.delete('/posts/$postId/comments/$commentId');
  }
}

