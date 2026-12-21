import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/models/post_model.dart';
import '../../domain/models/post_image_input.dart';
import '../../domain/repositories/post_repository.dart';
import 'saved_posts_controller.dart';

class PostController extends ChangeNotifier {
  final PostRepository _postRepository;

  List<PostModel> _posts = [];
  bool _isLoading = false;
  bool _isCreating = false;
  String? _errorMessage;
  int _currentPage = 0;
  bool _hasMore = true;
  int _session = 0;
  final _detailReads = <int, Object>{};
  final _unavailablePosts = <int>{};
  int _uploadTotal = 0, _uploaded = 0;
  String? get uploadProgressLabel => _uploadTotal == 0
      ? null
      : 'Đang tải ảnh ${(_uploaded + 1).clamp(1, _uploadTotal)}/$_uploadTotal…';

  Future<List<String>> _prepareImages(
      List<PostImageInput> images, List<String> staged, int session) async {
    if (images.length > 5) throw StateError('Mỗi bài viết tối đa 5 ảnh.');
    _uploadTotal = images.where((image) => image.file != null).length;
    _uploaded = 0;
    final urls = <String>[];
    for (final image in images) {
      if (session != _session) throw StateError('Phiên đăng nhập đã thay đổi.');
      if (image.file != null) {
        notifyListeners();
        final url = await _postRepository.uploadImage(image.file!);
        staged.add(url);
        urls.add(url);
        _uploaded++;
        if (session != _session) {
          throw StateError('Phiên đăng nhập đã thay đổi.');
        }
      } else {
        urls.add(image.url!);
      }
    }
    _uploadTotal = 0;
    notifyListeners();
    return urls;
  }

  Future<bool> _discardStaged(List<String> staged, int session) async {
    var complete = true;
    for (final url in staged) {
      if (session != _session) return false;
      try {
        await _postRepository.discardUpload(url);
      } catch (_) {
        complete = false;
      }
    }
    return complete;
  }

  final SavedPostsController? savedPosts;
  int _feedGeneration = 0;
  PostController(this._postRepository, {this.savedPosts}) {
    savedPosts?.addListener(_savedChanged);
  }
  void _savedChanged() {
    _posts.removeWhere((p) => savedPosts!.isBlocked(p.authorId));
    notifyListeners();
  }

  @override
  void dispose() {
    savedPosts?.removeListener(_savedChanged);
    _session++;
    _detailReads.clear();
    _unavailablePosts.clear();
    super.dispose();
  }

  List<PostModel> get posts => _posts;
  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _hasMore;
  bool isPostUnavailable(int id) => _unavailablePosts.contains(id);

  bool _accessDenied(Object error) =>
      error is ApiException &&
      (error.statusCode == 401 ||
          error.statusCode == 403 ||
          error.statusCode == 404);

  void _forgetUnavailablePost(int id) {
    _unavailablePosts.add(id);
    _detailReads.remove(id);
    _posts.removeWhere((post) => post.id == id);
    // A feed read started before this denial must not put the old row back.
    _feedGeneration++;
    _isLoading = false;
    savedPosts?.invalidatePost(id);
  }

  void clear() {
    _session++;
    _detailReads.clear();
    _unavailablePosts.clear();
    _feedGeneration++;
    _posts = [];
    _currentPage = 0;
    _hasMore = true;
    _isLoading = false;
    _isCreating = false;
    _uploadTotal = _uploaded = 0;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> loadFeed({bool refresh = false}) async {
    if (refresh) {
      _feedGeneration++;
      _isLoading = false;
      _currentPage = 0;
      _hasMore = true;
    }

    if (_isLoading || !_hasMore) return;
    final session = _session, generation = _feedGeneration;
    final stamp = savedPosts?.beginRead();

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newPosts =
          await _postRepository.getFeed(page: _currentPage, size: 10);
      if (session != _session || generation != _feedGeneration) return;
      if (stamp != null) savedPosts!.reconcile(newPosts, stamp);
      if (newPosts.length < 10) {
        _hasMore = false;
      }
      final visible = newPosts
          .where((p) => savedPosts?.isBlocked(p.authorId) != true)
          .toList();
      for (final post in visible) {
        if (post.visibility == 'PUBLISHED') _unavailablePosts.remove(post.id);
      }
      if (refresh) {
        _posts = visible.toList();
      } else {
        _posts.addAll(visible);
      }
      _currentPage++;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (session != _session || generation != _feedGeneration) return;
      if (_accessDenied(e)) {
        _posts = [];
        _currentPage = 0;
        _hasMore = true;
      }
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> toggleLike(PostModel post) async {
    final session = _session;
    _errorMessage = null;
    final originalState = post.isLiked;
    final originalCount = post.likeCount;

    // Optimistic UI update
    final newIsLiked = !originalState;
    final newCount = newIsLiked
        ? originalCount + 1
        : (originalCount > 0 ? originalCount - 1 : 0);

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
      return session == _session;
    } catch (e) {
      if (session != _session) return false;
      _errorMessage = e.toString();
      if (_accessDenied(e)) {
        _forgetUnavailablePost(post.id);
      } else {
        // Network/server failure does not establish that content access was revoked.
        final currentIndex = _posts.indexWhere((p) => p.id == post.id);
        if (currentIndex != -1) {
          _posts[currentIndex] =
              post.copyWith(isLiked: originalState, likeCount: originalCount);
        }
      }
      notifyListeners();
      return false;
    }
  }

  Future<PostModel?> createPost({
    required String text,
    File? imageFile,
    List<PostImageInput>? images,
    String? locationName,
  }) async {
    if (_isCreating) return null;
    final session = _session;
    final staged = <String>[];
    final stamp = savedPosts?.beginRead();
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String? uploadedImageUrl;
      List<String>? imageUrls;
      if (images != null) {
        imageUrls = await _prepareImages(images, staged, session);
      }
      if (imageFile != null) {
        uploadedImageUrl = await _postRepository.uploadImage(imageFile);
        staged.add(uploadedImageUrl);
      }
      if (session != _session) return null;

      final created = await _postRepository.createPost(
        text: text,
        imageUrl: uploadedImageUrl,
        imageUrls: imageUrls,
        locationName: locationName,
      );

      // Prepend to top of feed
      if (session != _session) return null;
      if (stamp != null) savedPosts!.reconcile([created], stamp);
      _posts.insert(0, created);
      _isCreating = false;
      notifyListeners();
      return created;
    } catch (e) {
      final cleaned = await _discardStaged(staged, session);
      if (session != _session) return null;
      _uploadTotal = 0;
      _errorMessage =
          '${e.toString()}${cleaned ? '' : ' Một số ảnh tải lên chưa được dọn hoặc đã được sử dụng. Vui lòng kiểm tra bảng tin trước khi gửi lại.'}';
      _isCreating = false;
      notifyListeners();
      return null;
    }
  }

  Future<PostModel?> getPostDetail(int id) async {
    final session = _session;
    final read = Object();
    _detailReads[id] = read;
    final stamp = savedPosts?.beginRead();
    try {
      final post = await _postRepository.getPostById(id);
      if (session != _session || !identical(_detailReads[id], read)) {
        return null;
      }
      final wasUnavailable = _unavailablePosts.remove(id);
      if (stamp != null) savedPosts!.reconcile([post], stamp);
      final index = _posts.indexWhere((p) => p.id == id);
      if (index != -1) {
        _posts[index] = post;
        notifyListeners();
      } else if (wasUnavailable) {
        notifyListeners();
      }
      return post;
    } catch (e) {
      if (session != _session || !identical(_detailReads[id], read)) {
        return null;
      }
      _errorMessage = e.toString();
      if (_accessDenied(e)) {
        _forgetUnavailablePost(id);
        notifyListeners();
      }
      rethrow;
    } finally {
      if (identical(_detailReads[id], read)) _detailReads.remove(id);
    }
  }

  Future<PostModel?> updatePost({
    required int id,
    required String text,
    File? newImageFile,
    List<PostImageInput>? images,
    String? currentImageUrl,
    bool removeImage = false,
    String? locationName,
  }) async {
    if (_isCreating) return null;
    final session = _session;
    final staged = <String>[];
    final stamp = savedPosts?.beginRead();
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String? finalImageUrl;
      List<String>? imageUrls;
      if (images != null) {
        imageUrls = await _prepareImages(images, staged, session);
      } else if (removeImage) {
        finalImageUrl = null;
      } else if (newImageFile != null) {
        finalImageUrl = await _postRepository.uploadImage(newImageFile);
        staged.add(finalImageUrl);
      } else {
        finalImageUrl = currentImageUrl;
      }

      if (session != _session) return null;
      final updated = await _postRepository.updatePost(
        id: id,
        text: text,
        imageUrl: finalImageUrl,
        imageUrls: imageUrls,
        locationName: locationName,
        removeImage: images == null && removeImage,
      );

      if (session != _session) return null;
      if (stamp != null) savedPosts!.reconcile([updated], stamp);
      final index = _posts.indexWhere((p) => p.id == id);
      if (index != -1) {
        _posts[index] = updated;
      }
      _isCreating = false;
      notifyListeners();
      return updated;
    } catch (e) {
      final cleaned = await _discardStaged(staged, session);
      if (session != _session) return null;
      _uploadTotal = 0;
      _errorMessage =
          '${e.toString()}${cleaned ? '' : ' Một số ảnh tải lên chưa được dọn hoặc đã được sử dụng. Vui lòng kiểm tra bảng tin trước khi gửi lại.'}';
      _isCreating = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deletePost(int id) async {
    final session = _session;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _postRepository.deletePost(id);
      if (session != _session) return false;
      savedPosts?.invalidatePost(id);
      _posts.removeWhere((p) => p.id == id);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (session != _session) return false;
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
