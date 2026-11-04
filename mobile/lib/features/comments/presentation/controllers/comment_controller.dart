import 'package:flutter/foundation.dart';
import '../../domain/models/comment_model.dart';
import '../../domain/repositories/comment_repository.dart';

class CommentController extends ChangeNotifier {
  final CommentRepository _commentRepository;

  List<CommentModel> _comments = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  CommentController(this._commentRepository);

  List<CommentModel> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<void> loadComments(int postId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _comments = await _commentRepository.getComments(postId);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CommentModel?> addComment({
    required int postId,
    required String text,
    int? parentCommentId,
  }) async {
    if (_isSubmitting || text.trim().isEmpty) return null;

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newComment = await _commentRepository.createComment(
        postId: postId,
        text: text.trim(),
        parentCommentId: parentCommentId,
      );

      _comments.add(newComment);
      _isSubmitting = false;
      notifyListeners();
      return newComment;
    } catch (e) {
      _errorMessage = e.toString();
      _isSubmitting = false;
      notifyListeners();
      return null;
    }
  }
}

