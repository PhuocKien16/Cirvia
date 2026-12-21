import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../auth/domain/models/user_model.dart';
import '../../../posts/domain/models/post_model.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../../posts/domain/repositories/post_repository.dart';
import '../../../posts/presentation/controllers/saved_posts_controller.dart';
import '../../domain/models/public_profile_model.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';

class ProfileController extends ChangeNotifier {
  // Own-profile presentation state belongs to the current account session.
  bool showSaved = false;
  double scrollOffset = 0;
  final PostRepository _postRepository;
  final ProfileRepository? _profileRepository;
  final int? publicUserId;
  final FriendRequestController? _relationships;
  final SavedPostsController? savedPosts;
  bool _accessRestricted = false;
  int _relationshipSession = 0;
  int _friendRevision = 0;
  bool get accessRestricted => _accessRestricted;
  ProfileController(this._postRepository,
      [this._profileRepository,
      this.publicUserId,
      this._relationships,
      this.savedPosts]) {
    _relationshipSession = _relationships?.sessionRevision ?? 0;
    _friendRevision = _relationships?.relationshipRevision ?? 0;
    if (publicUserId != null) _relationships?.addListener(_syncAccess);
  }

  void _syncAccess() {
    if (_relationshipSession != _relationships?.sessionRevision) {
      _relationshipSession = _relationships?.sessionRevision ?? 0;
      clear();
      return;
    }
    final target = publicUserId;
    if (target == null) return;
    final state = _relationships?.relationshipFor(target)?.state;
    if (state == RelationshipState.unavailable) {
      _restrictAccess();
    } else if (_accessRestricted && state != null) {
      _accessRestricted = false;
      notifyListeners();
    }
    final revision = _relationships?.relationshipRevision ?? 0;
    if (revision != _friendRevision) {
      _friendRevision = revision;
      _publicProfile = _publicProfile?.copyWith(clearFriendsCount: true);
      if (!_accessRestricted) unawaited(loadProfilePosts(refresh: true));
    }
  }

  void _restrictAccess() {
    _generation++;
    _accessRestricted = true;
    _myPosts = [];
    _publicProfile = null;
    _totalPostCount = 0;
    _hasMore = _isLoading = _isLoadingMore = false;
    _errorMessage = null;
    notifyListeners();
  }

  List<PostModel> _myPosts = [];
  PublicProfileModel? _publicProfile;
  int _totalPostCount = 0;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 0;
  int _generation = 0;
  int _sessionVersion = 0;
  String? _errorMessage;
  bool _isSavingProfile = false;
  String? _profileUpdateError;
  static const int _pageSize = 10;

  List<PostModel> get myPosts => List.unmodifiable(_myPosts);
  PublicProfileModel? get publicProfile => _publicProfile;
  int get totalPostCount => _totalPostCount;
  int get loadedPostCount => _myPosts.length;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  int get currentPage => _currentPage;
  String? get errorMessage => _errorMessage;
  bool get isSavingProfile => _isSavingProfile;
  String? get profileUpdateError => _profileUpdateError;

  void clear() {
    showSaved = false;
    scrollOffset = 0;
    _generation++;
    _sessionVersion++;
    _myPosts = [];
    _publicProfile = null;
    _accessRestricted = false;
    _totalPostCount = 0;
    _isLoading = false;
    _isLoadingMore = false;
    _hasMore = true;
    _currentPage = 0;
    _errorMessage = null;
    _isSavingProfile = false;
    _profileUpdateError = null;
    notifyListeners();
  }

  Future<PaginatedResult<PostModel>> _page(int page) {
    final id = publicUserId;
    return id == null
        ? _postRepository.getMyPostsPaginated(page: page, size: _pageSize)
        : _profileRepository!
            .getUserPostsPaginated(id, page: page, size: _pageSize);
  }

  Future<void> loadProfilePosts(
      {bool refresh = false, int? currentUserId}) async {
    if (publicUserId != null &&
        _relationships?.relationshipFor(publicUserId!)?.state ==
            RelationshipState.unavailable) {
      _restrictAccess();
      return;
    }
    if (publicUserId != null) {
      _myPosts = [];
      _publicProfile = null;
      _totalPostCount = 0;
      _hasMore = false;
    }
    final generation = ++_generation;
    final stamp = savedPosts?.beginRead();
    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    notifyListeners();
    try {
      final page = await _page(0);
      final targetId = publicUserId ?? currentUserId ?? _publicProfile?.id;
      final profile = targetId == null || _profileRepository == null
          ? null
          : await _profileRepository!.getPublicProfile(targetId);
      if (generation != _generation) return;
      if (stamp != null) savedPosts!.reconcile(page.items, stamp);
      _myPosts = {for (final p in page.items) p.id: p}.values.toList();
      _publicProfile = profile;
      _totalPostCount = page.totalElements;
      _currentPage = page.currentPage;
      _hasMore = page.currentPage + 1 < page.totalPages;
    } catch (e) {
      if (generation != _generation) return;
      if (publicUserId != null && e is ApiException && e.statusCode == 404) {
        _restrictAccess();
        return;
      }
      _errorMessage = e.toString();
    } finally {
      if (generation == _generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMorePosts() async {
    if (_accessRestricted || _isLoadingMore || !_hasMore || _isLoading) return;
    final generation = _generation;
    final stamp = savedPosts?.beginRead();
    _isLoadingMore = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final page = await _page(_currentPage + 1);
      if (generation != _generation) return;
      if (stamp != null) savedPosts!.reconcile(page.items, stamp);
      _myPosts = {
        for (final p in [..._myPosts, ...page.items]) p.id: p
      }.values.toList();
      _currentPage = page.currentPage;
      _totalPostCount = page.totalElements;
      _hasMore =
          page.currentPage + 1 < page.totalPages && page.items.isNotEmpty;
    } catch (e) {
      if (generation == _generation &&
          publicUserId != null &&
          e is ApiException &&
          e.statusCode == 404) {
        _restrictAccess();
        return;
      }
      if (generation == _generation) _errorMessage = e.toString();
    } finally {
      if (generation == _generation) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<String?> validateAvatar(File file) async {
    final size = await file.length();
    if (size == 0 || size > 5 * 1024 * 1024) {
      return 'Ảnh phải có dung lượng từ 1 byte đến 5 MiB.';
    }
    final extension = file.path.split('.').last.toLowerCase();
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
      return 'Chỉ chấp nhận JPEG, PNG hoặc WebP.';
    }
    final handle = await file.open();
    try {
      final b = await handle.read(12);
      final jpeg = b.length >= 3 && b[0] == 255 && b[1] == 216 && b[2] == 255;
      final png = b.length >= 8 &&
          listEquals(b.take(8).toList(), [137, 80, 78, 71, 13, 10, 26, 10]);
      final webp = b.length == 12 &&
          String.fromCharCodes(b.take(4)) == 'RIFF' &&
          String.fromCharCodes(b.skip(8)) == 'WEBP';
      if (!(extension == 'png'
          ? png
          : extension == 'webp'
              ? webp
              : jpeg)) {
        return 'Nội dung ảnh không hợp lệ.';
      }
    } finally {
      await handle.close();
    }
    return null;
  }

  Future<UserModel?> updateProfile({
    required String displayName,
    String? bio,
    File? newAvatarFile,
    String? currentAvatarId,
  }) async {
    if (_isSavingProfile || publicUserId != null) return null;
    final name = displayName.trim();
    _profileUpdateError = null;
    if (name.isEmpty || name.length > 50) {
      _profileUpdateError = 'Tên hiển thị phải từ 1 đến 50 ký tự.';
    } else if ((bio?.length ?? 0) > 300) {
      _profileUpdateError = 'Tiểu sử không được vượt quá 300 ký tự.';
    } else if (_profileRepository == null) {
      _profileUpdateError = 'Chưa kết nối được dịch vụ hồ sơ.';
    }
    if (_profileUpdateError != null) {
      notifyListeners();
      return null;
    }
    final session = _sessionVersion;
    _isSavingProfile = true;
    notifyListeners();
    try {
      String? avatar;
      if (newAvatarFile != null) {
        final error = await validateAvatar(newAvatarFile);
        if (error != null) throw Exception(error);
        if (session != _sessionVersion) return null;
        avatar = await _profileRepository!.uploadAvatar(newAvatarFile);
      }
      if (session != _sessionVersion) return null;
      final user = await _profileRepository!.updateProfile(
        displayName: name,
        bio: bio?.trim() ?? '',
        avatarId: avatar,
      );
      return session == _sessionVersion ? user : null;
    } catch (e) {
      if (session == _sessionVersion) {
        _profileUpdateError = e.toString().replaceFirst('Exception: ', '');
      }
      return null;
    } finally {
      if (session == _sessionVersion) {
        _isSavingProfile = false;
        notifyListeners();
      }
    }
  }

  Future<void> toggleLike(PostModel post) async {
    final generation = _generation;
    try {
      if (post.isLiked) {
        await _postRepository.unlikePost(post.id);
      } else {
        await _postRepository.likePost(post.id);
      }
      if (generation != _generation) return;
      final stamp = savedPosts?.beginRead();
      final latest = await _postRepository.getPostById(post.id);
      if (generation != _generation) return;
      if (stamp != null) savedPosts!.reconcile([latest], stamp);
      final index = _myPosts.indexWhere((p) => p.id == post.id);
      if (index != -1) _myPosts[index] = latest;
      notifyListeners();
    } catch (e) {
      if (generation == _generation) {
        _errorMessage = e.toString();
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
    final before = _myPosts.length;
    _myPosts.removeWhere((p) => p.id == id);
    if (before != _myPosts.length && _totalPostCount > 0) _totalPostCount--;
    notifyListeners();
  }

  Future<bool> deletePost(int id) async {
    final session = _sessionVersion;
    try {
      await _postRepository.deletePost(id);
      if (session != _sessionVersion) return false;
      savedPosts?.invalidatePost(id);
      await loadProfilePosts(refresh: true);
      return true;
    } catch (e) {
      if (session == _sessionVersion) {
        _errorMessage = e.toString();
        notifyListeners();
      }
      return false;
    }
  }

  @override
  void dispose() {
    if (publicUserId != null) _relationships?.removeListener(_syncAccess);
    _generation++;
    _sessionVersion++;
    super.dispose();
  }
}
