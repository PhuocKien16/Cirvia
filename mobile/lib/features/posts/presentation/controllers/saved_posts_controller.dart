import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../domain/models/bookmark_state.dart';
import '../../domain/models/post_model.dart';
import '../../domain/repositories/saved_post_repository.dart';

class BookmarkRead {
  final int session, visibility, sequence;
  final Map<int, int> epochs;
  BookmarkRead(this.session, this.visibility, this.sequence, this.epochs);
}

class SavedPostsController extends ChangeNotifier {
  final SavedPostRepository _repository;
  final FriendRequestController? relationships;
  SavedPostsController(this._repository, {this.relationships}) {
    _relationshipSession = relationships?.sessionRevision ?? 0;
    _revision = relationships?.relationshipRevision ?? 0;
    relationships?.addListener(_relationshipsChanged);
  }
  final _states = <int, BookmarkState>{};
  final _epochs = <int, int>{}, _readOrder = <int, int>{};
  final _busy = <int>{};
  final _errors = <int, String>{};
  List<PostModel> _items = [];
  int _session = 0,
      _visibility = 0,
      _sequence = 0,
      _generation = 0,
      _page = -1,
      _revision = 0,
      _relationshipSession = 0;
  bool _disposed = false, _initialized = false;
  bool loading = false, loadingMore = false, hasMore = false;
  String? error, moreError;
  int? totalElements;
  int get session => _session;
  List<PostModel> get items => List.unmodifiable(_items);
  bool isBusy(int id) => _busy.contains(id);
  String? errorFor(int id) => _errors[id];
  bool isBlocked(int author) =>
      relationships?.relationshipFor(author)?.state ==
      RelationshipState.unavailable;
  bool _current(int s) => !_disposed && s == _session;
  BookmarkState stateFor(PostModel post) => isBlocked(post.authorId)
      ? BookmarkState(postId: post.id, isSaved: false, canSave: false)
      : _states[post.id] ??
          BookmarkState(
              postId: post.id, isSaved: post.isSaved, canSave: post.canSave);
  BookmarkRead beginRead() =>
      BookmarkRead(_session, _visibility, ++_sequence, Map.of(_epochs));
  void reconcile(List<PostModel> rows, BookmarkRead stamp) {
    if (!_current(stamp.session) || stamp.visibility != _visibility) return;
    for (final post in rows) {
      if ((_epochs[post.id] ?? 0) != (stamp.epochs[post.id] ?? 0) ||
          _busy.contains(post.id) ||
          (_readOrder[post.id] ?? 0) > stamp.sequence) {
        continue;
      }
      _states[post.id] = BookmarkState(
          postId: post.id, isSaved: post.isSaved, canSave: post.canSave);
      _readOrder[post.id] = stamp.sequence;
    }
    notifyListeners();
  }

  String _message(Object e) =>
      e is ApiException && e.code?.startsWith('NETWORK') != true
          ? e.message
          : 'Không thể cập nhật bài đã lưu. Vui lòng kiểm tra mạng và thử lại.';
  bool _unavailable(Object e) =>
      e is ApiException && (e.statusCode == 403 || e.statusCode == 404);

  void _relationshipsChanged() {
    if (_disposed) return;
    if (_relationshipSession != relationships?.sessionRevision) {
      _relationshipSession = relationships?.sessionRevision ?? 0;
      clear();
      return;
    }
    if (_revision == relationships?.relationshipRevision) return;
    _revision = relationships?.relationshipRevision ?? 0;
    _visibility++;
    _generation++;
    _items = [];
    totalElements = null;
    loading = loadingMore = hasMore = false;
    notifyListeners();
    if (_initialized) unawaited(refresh());
  }

  Future<bool> toggle(PostModel post) async {
    final before = stateFor(post);
    if (_disposed || !before.canSave || !_busy.add(post.id)) return false;
    final s = _session, visibility = _visibility;
    _epochs[post.id] = (_epochs[post.id] ?? 0) + 1;
    _generation++;
    loading = loadingMore = false;
    _errors.remove(post.id);
    notifyListeners();
    var success = false;
    try {
      final result = await _repository.setSaved(post.id, !before.isSaved);
      if (!_current(s) || visibility != _visibility) return false;
      _states[post.id] = result;
      if (!result.isSaved) _items.removeWhere((p) => p.id == post.id);
      success = true;
    } catch (e) {
      if (!_current(s) || visibility != _visibility) return false;
      _errors[post.id] = _unavailable(e)
          ? 'Bài viết không còn khả dụng hoặc bạn không có quyền truy cập.'
          : _message(e);
      if (_unavailable(e)) {
        _states[post.id] =
            BookmarkState(postId: post.id, isSaved: false, canSave: false);
        _items.removeWhere((p) => p.id == post.id);
      } else {
        // A network failure may follow a committed write; read server state before deciding the icon.
        try {
          final actual = await _repository.readState(post.id);
          if (_current(s) && visibility == _visibility) {
            _states[post.id] = actual;
          }
        } catch (readError) {
          if (_current(s) &&
              visibility == _visibility &&
              _unavailable(readError)) {
            _states[post.id] =
                BookmarkState(postId: post.id, isSaved: false, canSave: false);
            _items.removeWhere((p) => p.id == post.id);
          }
        }
      }
    } finally {
      if (_current(s)) {
        _epochs[post.id] = (_epochs[post.id] ?? 0) + 1;
        _busy.remove(post.id);
        notifyListeners();
      }
    }
    if (_current(s) && _initialized) await refresh();
    return _current(s) && success;
  }

  Future<void> refresh() => _load(true);
  void invalidatePost(int id) {
    _epochs[id] = (_epochs[id] ?? 0) + 1;
    _states[id] = BookmarkState(postId: id, isSaved: false, canSave: false);
    _items.removeWhere((p) => p.id == id);
    notifyListeners();
    if (_initialized) unawaited(refresh());
  }

  Future<void> loadMore() => _load(false);
  Future<void> _load(bool refresh) async {
    if (_disposed || (!refresh && (loading || loadingMore || !hasMore))) return;
    _initialized = true;
    final s = _session, generation = refresh ? ++_generation : _generation;
    final stamp = beginRead();
    if (refresh) {
      loading = true;
      loadingMore = false;
      error = null;
    } else {
      loadingMore = true;
    }
    moreError = null;
    notifyListeners();
    try {
      final page = await _repository.getSaved(page: refresh ? 0 : _page + 1);
      if (!_current(s) || generation != _generation) return;
      _items = {
        for (final p in [...(refresh ? <PostModel>[] : _items), ...page.items])
          p.id: p
      }.values.toList();
      _page = page.currentPage;
      totalElements = page.totalElements;
      hasMore = _page + 1 < page.totalPages;
      reconcile(page.items, stamp);
    } catch (e) {
      if (!_current(s) || generation != _generation) return;
      if (refresh) {
        error = _message(e);
      } else {
        moreError = _message(e);
      }
      if (_unavailable(e) || (e is ApiException && e.statusCode == 401)) {
        _items = [];
        totalElements = null;
        hasMore = false;
      }
    } finally {
      if (_current(s) && generation == _generation) {
        loading = loadingMore = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    if (_disposed) return;
    _session++;
    _visibility++;
    _generation++;
    _states.clear();
    _epochs.clear();
    _readOrder.clear();
    _busy.clear();
    _errors.clear();
    _items = [];
    _page = -1;
    totalElements = null;
    _initialized = false;
    loading = loadingMore = hasMore = false;
    error = moreError = null;
    _revision = relationships?.relationshipRevision ?? 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    relationships?.removeListener(_relationshipsChanged);
    super.dispose();
  }
}
