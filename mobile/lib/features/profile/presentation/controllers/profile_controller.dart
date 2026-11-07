import 'package:flutter/foundation.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/repositories/post_repository.dart';

class ProfileController extends ChangeNotifier {
  final PostRepository _postRepository;

  List<PostModel> _myPosts = [];
  int _totalPostCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  ProfileController(this._postRepository);

  List<PostModel> get myPosts => _myPosts;
  int get totalPostCount => _totalPostCount;
  int get loadedPostCount => _myPosts.length;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clear() {
    _myPosts = [];
    _totalPostCount = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadProfilePosts() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final paginated = await _postRepository.getMyPostsPaginated(page: 0, size: 20);
      _myPosts = paginated.items;
      _totalPostCount = paginated.totalElements;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleLike(PostModel post) async {
    final originalState = post.isLiked;
    final originalCount = post.likeCount;

    final newIsLiked = !originalState;
    final newCount = newIsLiked ? originalCount + 1 : (originalCount > 0 ? originalCount - 1 : 0);

    final index = _myPosts.indexWhere((p) => p.id == post.id);
    if (index != -1) {
      _myPosts[index] = post.copyWith(isLiked: newIsLiked, likeCount: newCount);
      notifyListeners();
    }

    try {
      if (newIsLiked) {
        await _postRepository.likePost(post.id);
      } else {
        await _postRepository.unlikePost(post.id);
      }
    } catch (e) {
      if (index != -1) {
        _myPosts[index] = post.copyWith(isLiked: originalState, likeCount: originalCount);
        notifyListeners();
      }
    }
  }

  void onPostUpdated(PostModel updated) {
    final index = _myPosts.indexWhere((p) => p.id == updated.id);
    if (index != -1) {
      _myPosts[index] = updated;
      notifyListeners();
    }
  }

  void onPostDeleted(int id) {
    final index = _myPosts.indexWhere((p) => p.id == id);
    if (index != -1) {
      _myPosts.removeAt(index);
      if (_totalPostCount > 0) {
        _totalPostCount--;
      }
      notifyListeners();
    }
  }

  Future<bool> deletePost(int id) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _postRepository.deletePost(id);
      onPostDeleted(id);
      _isLoading = false;
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
