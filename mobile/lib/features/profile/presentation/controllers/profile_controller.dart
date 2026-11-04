import 'package:flutter/foundation.dart';
import '../../posts/domain/models/post_model.dart';
import '../../posts/domain/repositories/post_repository.dart';

class ProfileController extends ChangeNotifier {
  final PostRepository _postRepository;

  List<PostModel> _myPosts = [];
  bool _isLoading = false;
  String? _errorMessage;

  ProfileController(this._postRepository);

  List<PostModel> get myPosts => _myPosts;
  int get postCount => _myPosts.length;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadProfilePosts() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _myPosts = await _postRepository.getMyPosts(page: 0, size: 50);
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
}
