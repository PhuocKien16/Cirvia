import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../domain/models/blocked_user_model.dart';
import '../../domain/repositories/blocking_repository.dart';

class BlockingController extends ChangeNotifier {
  final BlockingRepository _repository;
  final FriendRequestController relationships;
  BlockingController(this._repository, this.relationships) {
    relationships.addListener(_relationshipChanged);
  }
  List<BlockedUserModel> _items = [];
  int _session = 0, _generation = 0, _page = -1;
  bool _disposed = false;
  bool loading = false, loadingMore = false, hasMore = false;
  int? total;
  String? error, moreError;
  List<BlockedUserModel> get items => List.unmodifiable(_items);
  bool isBusy(int userId) => relationships.isBusy(userId);
  String? errorFor(int userId) => relationships.errorFor(userId);
  void _relationshipChanged() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int session) => !_disposed && session == _session;
  Future<bool> setBlocked(int userId, bool blocked) async {
    if (_disposed || isBusy(userId)) return false;
    final session = _session;
    final success = await relationships.updateFriendship(
        userId,
        () =>
            blocked ? _repository.block(userId) : _repository.unblock(userId));
    if (!_current(session) || !success) return false;
    _generation++;
    _items = _items.where((u) => u.userId != userId).toList();
    await refresh();
    return _current(session);
  }

  Future<void> refresh() => _load(refresh: true);
  Future<void> loadMore() => _load(refresh: false);
  Future<void> _load({required bool refresh}) async {
    if (_disposed || (!refresh && (loading || loadingMore || !hasMore))) return;
    final session = _session,
        generation = refresh ? ++_generation : _generation;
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
      final page = await _repository.getBlocked(page: refresh ? 0 : _page + 1);
      if (!_current(session) || generation != _generation) return;
      _items = {
        for (final user in [
          ...(refresh ? <BlockedUserModel>[] : _items),
          ...page.items
        ])
          user.userId: user
      }.values.toList();
      _page = page.currentPage;
      total = page.totalElements;
      hasMore = _page + 1 < page.totalPages;
    } catch (e) {
      if (!_current(session) || generation != _generation) return;
      final message = e is ApiException && e.code?.startsWith('NETWORK') != true
          ? e.message
          : 'Không thể tải tài khoản đã chặn. Vui lòng kiểm tra mạng và thử lại.';
      if (refresh) {
        error = message;
      } else {
        moreError = message;
      }
    } finally {
      if (_current(session) && generation == _generation) {
        loading = loadingMore = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    if (_disposed) return;
    _session++;
    _generation++;
    _page = -1;
    _items = [];
    total = null;
    loading = loadingMore = hasMore = false;
    error = moreError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    relationships.removeListener(_relationshipChanged);
    super.dispose();
  }
}
