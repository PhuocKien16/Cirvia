import 'package:flutter/foundation.dart';
import '../../domain/models/comment_model.dart';
import '../../domain/repositories/comment_repository.dart';

class CommentController extends ChangeNotifier {
  final CommentRepository _commentRepository;

  List<CommentModel> _comments = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _session = 0, _loadGeneration = 0;
  bool _disposed = false;
  bool _current(int session) => !_disposed && session == _session;

  CommentController(this._commentRepository);

  List<CommentModel> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  void clear() {
    if (_disposed) return;
    _session++;
    _loadGeneration++;
    _comments = [];
    _isLoading = false;
    _isSubmitting = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadComments(int postId) async {
    final session = _session, generation = ++_loadGeneration;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final comments = await _commentRepository.getComments(postId);
      if (!_current(session) || generation != _loadGeneration) return;
      _comments = comments;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (!_current(session) || generation != _loadGeneration) return;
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
    // Match the existing @Size(max=1000) server limit, including UTF-16 emoji length.
    if (text.trim().length > 1000) {
      _errorMessage = 'Bình luận quá dài. Vui lòng rút ngắn nội dung.';
      notifyListeners();
      return null;
    }
    final session = _session;

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newComment = await _commentRepository.createComment(
        postId: postId,
        text: text.trim(),
        parentCommentId: parentCommentId,
      );

      if (!_current(session)) return null;
      _comments.add(newComment);
      _isSubmitting = false;
      notifyListeners();
      return newComment;
    } catch (e) {
      if (!_current(session)) return null;
      _errorMessage = e.toString();
      _isSubmitting = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteComment({
    required int postId,
    required int commentId,
  }) async {
    final session = _session;
    _errorMessage = null;

    try {
      await _commentRepository.deleteComment(
          postId: postId, commentId: commentId);
      if (!_current(session)) return false;
      // Remove the comment and any direct replies that belonged to it
      _comments.removeWhere(
          (c) => c.id == commentId || c.parentCommentId == commentId);
      notifyListeners();
      return true;
    } catch (e) {
      if (!_current(session)) return false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    super.dispose();
  }
}
