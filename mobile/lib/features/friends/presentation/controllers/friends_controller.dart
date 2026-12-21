import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../domain/models/friend_model.dart';
import '../../domain/repositories/friends_repository.dart';

class FriendsController extends ChangeNotifier {
  final FriendsRepository _repository;
  final FriendRequestController relationships;
  final Duration debounceDuration;
  final int? ownerId;
  bool get isOwnList => ownerId == null;
  FriendsController(this._repository, this.relationships,
      {this.ownerId,
      this.debounceDuration = const Duration(milliseconds: 400)}) {
    _observedRevision = relationships.relationshipRevision;
    _relationshipSession = relationships.sessionRevision;
    relationships.addListener(_onRelationshipChange);
  }
  Timer? _debounce;
  int _observedRevision = 0;
  int _relationshipSession = 0;
  int _session = 0, _generation = 0, _countGeneration = 0;
  int _page = -1;
  int? _totalFriends, _matchedTotal;
  String _query = '';
  List<FriendModel> _friends = [];
  bool _loading = false,
      _loadingMore = false,
      _countLoading = false,
      _hasMore = false;
  bool _initialized = false, _countRequested = false, _disposed = false;
  String? _error, _moreError, _countError;
  String? _actionError;
  Future<void>? _pageTask;

  String get query => _query;
  List<FriendModel> get friends => List.unmodifiable(_friends);
  int? get totalFriends => _totalFriends;
  int? get matchedTotal => _matchedTotal;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get countLoading => _countLoading;
  bool get hasMore => _hasMore;
  bool get validQuery =>
      _query.isEmpty || (_query.length >= 2 && _query.length <= 50);
  String? get error => _error;
  String? get moreError => _moreError;
  String? get countError => _countError;
  String? get actionError => _actionError;
  String? errorFor(int userId) => relationships.errorFor(userId);
  bool isBusy(int userId) => relationships.isBusy(userId);
  bool _current(int session) => !_disposed && session == _session;
  String _message(Object e) => e is ApiException
      ? e.code?.startsWith('NETWORK') == true
          ? 'Không thể kết nối Cirvia. Vui lòng kiểm tra mạng và thử lại.'
          : e.message
      : 'Không thể tải bạn bè. Vui lòng thử lại.';

  void _onRelationshipChange() {
    if (_disposed) return;
    if (_relationshipSession != relationships.sessionRevision) {
      _relationshipSession = relationships.sessionRevision;
      clear();
      return;
    }
    if (_observedRevision != relationships.relationshipRevision) {
      _observedRevision = relationships.relationshipRevision;
      _generation++;
      _countGeneration++;
      _loadingMore = false;
      _hasMore = false;
      _totalFriends = null;
      if (!isOwnList) {
        _friends = [];
        _matchedTotal = null;
      }
      final change = relationships.lastRelationshipChange;
      if (change != null && change.state != RelationshipState.friends) {
        _friends =
            _friends.where((friend) => friend.userId != change.userId).toList();
      }
      if (_initialized && validQuery) {
        unawaited(refresh());
      } else if (_countRequested) {
        unawaited(loadCount());
      }
    }
    notifyListeners();
  }

  void setQuery(String value) {
    final next = value.trim();
    if (_disposed || next == _query) return;
    _debounce?.cancel();
    _generation++;
    _query = next;
    _friends = [];
    _matchedTotal = null;
    _page = -1;
    _hasMore = _loadingMore = false;
    _moreError = null;
    _error = next.length > 50 ? 'Từ khóa tối đa 50 ký tự.' : null;
    _actionError = null;
    _loading = validQuery;
    notifyListeners();
    if (validQuery) {
      if (_query.isEmpty) {
        unawaited(refresh());
      } else {
        _debounce = Timer(debounceDuration, refresh);
      }
    }
  }

  Future<void> refresh() {
    if (_disposed || !validQuery) return Future.value();
    _initialized = true;
    _debounce?.cancel();
    final task = _loadPage(refresh: true);
    _pageTask = task;
    return task;
  }

  Future<void> loadMore() => _loadPage(refresh: false);
  Future<void> _loadPage({required bool refresh}) async {
    if (_disposed ||
        !validQuery ||
        (!refresh && (_loading || _loadingMore || !_hasMore))) {
      return;
    }
    final session = _session;
    final generation = refresh ? ++_generation : _generation;
    final countEpoch = _countGeneration;
    final epochs = relationships.relationshipEpochs;
    if (refresh) {
      _loading = true;
      _loadingMore = false;
      _error = null;
    } else {
      _loadingMore = true;
    }
    _moreError = null;
    notifyListeners();
    try {
      final result = await _repository.getFriends(
          ownerId: ownerId, query: _query, page: refresh ? 0 : _page + 1);
      if (!_current(session) || generation != _generation) return;
      _friends = {
        for (final friend in [
          ...(refresh ? <FriendModel>[] : _friends),
          ...result.items
        ])
          friend.userId: friend
      }.values.toList();
      _page = result.currentPage;
      _matchedTotal = result.totalElements;
      if (countEpoch == _countGeneration) {
        _totalFriends = result.totalFriends;
        _countError = null;
        _countGeneration++;
        _countLoading = false;
      }
      _hasMore = _page + 1 < result.totalPages;
      if (isOwnList) {
        relationships.mergeAcceptedFriends(
            result.items.map((f) => RelationshipModel(
                userId: f.userId,
                state: RelationshipState.friends,
                version: f.version)),
            epochs);
      }
    } catch (e) {
      if (!_current(session) || generation != _generation) return;
      if (!isOwnList &&
          e is ApiException &&
          (e.statusCode == 403 || e.statusCode == 404)) {
        _friends = [];
        _totalFriends = _matchedTotal = null;
        _hasMore = false;
        _countGeneration++;
        _countLoading = false;
        _error = _message(e);
        return;
      }
      if (refresh) {
        _error = _message(e);
      } else {
        _moreError = _message(e);
      }
    } finally {
      if (_current(session) && generation == _generation) {
        _loading = _loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadCount() async {
    if (_disposed) return;
    _countRequested = true;
    final session = _session, generation = ++_countGeneration;
    _countLoading = true;
    _countError = null;
    notifyListeners();
    try {
      final result = await _repository.getFriends(ownerId: ownerId, size: 1);
      if (!_current(session) || generation != _countGeneration) return;
      _totalFriends = result.totalFriends;
    } catch (e) {
      if (_current(session) && generation == _countGeneration) {
        if (!isOwnList) _totalFriends = null;
        _countError = _message(e);
        if (!isOwnList &&
            e is ApiException &&
            (e.statusCode == 403 || e.statusCode == 404)) {
          _generation++;
          _friends = [];
          _matchedTotal = null;
          _hasMore = _loading = _loadingMore = false;
          _error = _countError;
        }
      }
    } finally {
      if (_current(session) && generation == _countGeneration) {
        _countLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> unfriend(int userId, int version) async {
    if (_disposed || !isOwnList || isBusy(userId)) return false;
    final session = _session;
    _actionError = null;
    final success = await relationships.updateFriendship(
        userId, () => _repository.unfriend(userId, version));
    if (!_current(session)) return false;
    if (success && _pageTask != null) await _pageTask;
    if (!success && _current(session)) {
      _actionError = relationships.errorFor(userId) ??
          'Không thể hủy kết bạn. Vui lòng thử lại.';
      notifyListeners();
    }
    return _current(session) && success;
  }

  void clear() {
    if (_disposed) return;
    _session++;
    _generation++;
    _countGeneration++;
    _debounce?.cancel();
    _query = '';
    _friends = [];
    _page = -1;
    _totalFriends = _matchedTotal = null;
    _loading = _loadingMore = _countLoading = _hasMore = false;
    _initialized = _countRequested = false;
    _error = _moreError = _countError = _actionError = null;
    _pageTask = null;
    _observedRevision = relationships.relationshipRevision;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    _debounce?.cancel();
    relationships.removeListener(_onRelationshipChange);
    super.dispose();
  }
}
