import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../domain/models/post_model.dart';
import '../../domain/repositories/post_repository.dart';

class PostController extends ChangeNotifier {
  final PostRepository _postRepository;

  List<PostModel> _posts = [];
  bool _isLoading = false;
  bool _isCreating = false;
  String? _errorMessage;
  int _currentPage = 0;
  bool _hasMore = true;

  PostController(this._postRepository);

  List<PostModel> get posts => _posts;
  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _hasMore;

  void clear() {
    _posts = [];
    _currentPage = 0;
    _hasMore = true;
    _isLoading = false;
    _isCreating = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadFeed({bool refresh = false}) async {
    if (refresh) {
      _currentPage = 0;
      _hasMore = true;
      _posts = [];
    }

    if (_isLoading || !_hasMore) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newPosts = await _postRepository.getFeed(page: _currentPage, size: 10);
      if (newPosts.length < 10) {
        _hasMore = false;
      }
      _posts.addAll(newPosts);
      _currentPage++;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> toggleLike(PostModel post) async {
    final originalState = post.isLiked;
    final originalCount = post.likeCount;

    // Optimistic UI update
    final newIsLiked = !originalState;
    final newCount = newIsLiked ? originalCount + 1 : (originalCount > 0 ? originalCount - 1 : 0);

    final index = _posts.indexWhere((p) => p.id == post.id);
    if (index != -1) {
      _posts[index] = post.copyWith(isLiked: newIsLiked, likeCount: newCount);
      notifyListeners();
    }

    try {
      if (newIsLiked) {
        await _postRepository.likePost(post.id);
      } else {
        await _postRepository.unlikePost(post.id);
      }
      return true;
    } catch (e) {
      // Rollback on error
      if (index != -1) {
        _posts[index] = post.copyWith(isLiked: originalState, likeCount: originalCount);
        notifyListeners();
      }
      return false;
    }
  }

  Future<PostModel?> createPost({
    required String text,
    File? imageFile,
    String? locationName,
  }) async {
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String? uploadedImageUrl;
      if (imageFile != null) {
        uploadedImageUrl = await _postRepository.uploadImage(imageFile);
      }

      final created = await _postRepository.createPost(
        text: text,
        imageUrl: uploadedImageUrl,
        locationName: locationName,
      );

      // Prepend to top of feed
      _posts.insert(0, created);
      _isCreating = false;
      notifyListeners();
      return created;
    } catch (e) {
      _errorMessage = e.toString();
      _isCreating = false;
      notifyListeners();
      return null;
    }
  }

  Future<PostModel?> getPostDetail(int id) async {
    try {
      final post = await _postRepository.getPostById(id);
      final index = _posts.indexWhere((p) => p.id == id);
      if (index != -1) {
        _posts[index] = post;
        notifyListeners();
      }
      return post;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<PostModel?> updatePost({
    required int id,
    required String text,
    File? newImageFile,
    String? currentImageUrl,
    bool removeImage = false,
    String? locationName,
  }) async {
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String? finalImageUrl;
      if (removeImage) {
        finalImageUrl = null;
      } else if (newImageFile != null) {
        finalImageUrl = await _postRepository.uploadImage(newImageFile);
      } else {
        finalImageUrl = currentImageUrl;
      }

      final updated = await _postRepository.updatePost(
        id: id,
        text: text,
        imageUrl: finalImageUrl,
        locationName: locationName,
        removeImage: removeImage,
      );

      final index = _posts.indexWhere((p) => p.id == id);
      if (index != -1) {
        _posts[index] = updated;
      }
      _isCreating = false;
      notifyListeners();
      return updated;
    } catch (e) {
      _errorMessage = e.toString();
      _isCreating = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deletePost(int id) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _postRepository.deletePost(id);
      _posts.removeWhere((p) => p.id == id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
