import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';

abstract class CommentRepository {
  Future<List<CommentModel>> getComments(int postId);
  Future<CommentModel> createComment({
    required int postId,
    required String text,
    int? parentCommentId,
  });
  Future<void> deleteComment({
    required int postId,
    required int commentId,
  });
}

