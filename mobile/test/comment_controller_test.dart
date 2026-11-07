import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import 'package:cirvia_mobile/features/comments/domain/repositories/comment_repository.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';

class FakeCommentRepository implements CommentRepository {
  List<CommentModel> comments = [];

  @override
  Future<List<CommentModel>> getComments(int postId) async {
    return List.from(comments);
  }

  @override
  Future<CommentModel> createComment({
    required int postId,
    required String text,
    int? parentCommentId,
  }) async {
    final comment = CommentModel(
      id: comments.length + 1,
      postId: postId,
      authorId: 1,
      authorDisplayName: 'Commenter',
      text: text,
      parentCommentId: parentCommentId,
      createdAt: DateTime.now(),
      isAuthor: true,
    );
    comments.add(comment);
    return comment;
  }

  @override
  Future<void> deleteComment({
    required int postId,
    required int commentId,
  }) async {
    comments.removeWhere((c) => c.id == commentId || c.parentCommentId == commentId);
  }
}

void main() {
  group('CommentController Tests', () {
    late FakeCommentRepository fakeRepo;
    late CommentController controller;

    setUp(() {
      fakeRepo = FakeCommentRepository();
      controller = CommentController(fakeRepo);
    });

    test('loadComments populates comments successfully', () async {
      fakeRepo.comments = [
        CommentModel(
          id: 1,
          postId: 10,
          authorId: 2,
          authorDisplayName: 'User B',
          text: 'Great post!',
          createdAt: DateTime.now(),
          isAuthor: false,
        ),
      ];

      await controller.loadComments(10);
      expect(controller.comments.length, 1);
      expect(controller.comments.first.text, 'Great post!');
      expect(controller.isLoading, false);
      expect(controller.errorMessage, isNull);
    });

    test('addComment appends comment and replies', () async {
      final top = await controller.addComment(postId: 10, text: 'Top level comment');
      expect(top, isNotNull);
      expect(controller.comments.length, 1);

      final reply = await controller.addComment(
        postId: 10,
        text: 'Reply to top level',
        parentCommentId: top!.id,
      );
      expect(reply, isNotNull);
      expect(reply!.parentCommentId, top.id);
      expect(controller.comments.length, 2);
    });

    test('deleteComment removes parent comment and its direct replies', () async {
      final top = await controller.addComment(postId: 10, text: 'Parent');
      await controller.addComment(postId: 10, text: 'Child reply', parentCommentId: top!.id);
      expect(controller.comments.length, 2);

      final deleted = await controller.deleteComment(postId: 10, commentId: top.id);
      expect(deleted, true);
      expect(controller.comments.isEmpty, true);
    });
  });
}
