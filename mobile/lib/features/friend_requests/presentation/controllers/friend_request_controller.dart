import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../domain/models/friend_request_model.dart';
import '../../domain/repositories/friend_request_repository.dart';

class FriendRequestListState {
  List<FriendRequestModel> _items = [];
  int _page = -1;
  int _generation = 0;
  int _total = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;
  String? _moreError;
  List<FriendRequestModel> get items => List.unmodifiable(_items);
  int get total => _total;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;
  String? get moreError => _moreError;
  void _clear() {
    _generation++;
    _items = [];
    _page = -1;
    _total = 0;
    _loading = _loadingMore = _hasMore = false;
    _error = _moreError = null;
  }
}

class FriendRequestController extends ChangeNotifier {
  final FriendRequestRepository _repository;
  FriendRequestController(this._repository);
  final incoming = FriendRequestListState();
  final outgoing = FriendRequestListState();
  final _relationships = <int, RelationshipModel>{};
  final _errors = <int, String>{};
  final _versions = <int, int>{};
  final _loading = <int>{};
  final _mutating = <int>{};
  int _session = 0;
  bool _disposed = false;
  int _relationshipRevision = 0;
  RelationshipModel? _lastRelationshipChange;
  FriendRequestModel? detail;
  String? detailError;
  bool detailLoading = false;
  int _detailGeneration = 0;

  Future<void> loadIncomingRequest(int id, int expectedVersion) async {
    if (_disposed) return;
    final session = _session, generation = ++_detailGeneration;
    detail = null;
    detailError = null;
    detailLoading = true;
    notifyListeners();
    try {
      final request = await _repository.getIncomingRequest(id);
      if (!_current(session) || generation != _detailGeneration) return;
      if (request.id != id || request.version != expectedVersion) {
        detailError =
            'Lời mời này đã thay đổi. Hãy mở danh sách lời mời mới nhất.';
      } else {
        detail = request;
      }
    } catch (e) {
      if (_current(session) && generation == _detailGeneration) {
        detailError = _message(e);
      }
    } finally {
      if (_current(session) && generation == _detailGeneration) {
        detailLoading = false;
        notifyListeners();
      }
    }
  }

  int get relationshipRevision => _relationshipRevision;
  int get sessionRevision => _session;
  RelationshipModel? get lastRelationshipChange => _lastRelationshipChange;
  Map<int, int> get relationshipEpochs => Map.unmodifiable(_versions);

  void _remember(RelationshipModel result, {bool force = false}) {
    final before = _relationships[result.userId];
    _relationships[result.userId] = result;
    if (detail?.requester.id == result.userId &&
        result.state == RelationshipState.unavailable) {
      _detailGeneration++;
      detail = null;
      detailLoading = false;
      detailError = 'Lời mời không còn khả dụng. Vui lòng làm mới.';
    }
    if (force ||
        before?.state != result.state ||
        before?.version != result.version ||
        before?.blockedByMe != result.blockedByMe) {
      _lastRelationshipChange = result;
      _relationshipRevision++;
    }
  }

  // A paginated list may finish after a newer profile read or mutation. Only merge unchanged epochs.
  void mergeAcceptedFriends(
      Iterable<RelationshipModel> values, Map<int, int> epochs) {
    if (_disposed) return;
    bool changed = false;
    for (final value in values) {
      if (isBusy(value.userId) ||
          _versions[value.userId] != epochs[value.userId]) {
        continue;
      }
      _relationships[value.userId] = value;
      _versions[value.userId] = (_versions[value.userId] ?? 0) + 1;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<bool> updateFriendship(
          int userId, Future<RelationshipModel> Function() operation) =>
      _mutate(userId, operation);

  RelationshipModel? relationshipFor(int userId) => _relationships[userId];
  String? errorFor(int userId) => _errors[userId];
  bool isBusy(int userId) =>
      _loading.contains(userId) || _mutating.contains(userId);
  bool _current(int session) => !_disposed && session == _session;
  String _message(Object e) {
    if (e is ApiException) {
      if (e.code?.startsWith('NETWORK') == true) {
        return 'Không thể kết nối Cirvia. Vui lòng kiểm tra mạng và thử lại.';
      }
      return e.message;
    }
    return 'Không thể cập nhật lời mời. Vui lòng thử lại.';
  }

  Future<void> loadRelationship(int userId) async {
    if (_disposed || isBusy(userId)) return;
    final session = _session;
    final version = (_versions[userId] ?? 0) + 1;
    _versions[userId] = version;
    _loading.add(userId);
    _errors.remove(userId);
    notifyListeners();
    try {
      final result = await _repository.getRelationship(userId);
      if (_current(session) && _versions[userId] == version) {
        if (result.userId != userId) {
          throw ApiException('Phản hồi quan hệ không khớp người dùng.');
        }
        _remember(result);
      }
    } catch (e) {
      if (_current(session) && _versions[userId] == version) {
        _relationships.remove(
            userId); // Do not offer an action using unverified cached state.
        _errors[userId] = _message(e);
      }
    } finally {
      if (_current(session) && _versions[userId] == version) {
        _loading.remove(userId);
        notifyListeners();
      }
    }
  }

  Future<void> refreshLists() async {
    await Future.wait([
      loadRequests(incoming: true),
      loadRequests(incoming: false),
    ]);
  }

  Future<void> loadRequests(
      {required bool incoming, bool refresh = true}) async {
    if (_disposed) return;
    final list = incoming ? this.incoming : outgoing;
    if (!refresh && (list._loading || list._loadingMore || !list._hasMore)) {
      return;
    }
    final session = _session;
    final generation = refresh ? ++list._generation : list._generation;
    if (refresh) {
      list._loading = true;
      list._loadingMore = false;
      list._error = null;
    } else {
      list._loadingMore = true;
    }
    list._moreError = null;
    notifyListeners();
    try {
      final page = await _repository.getRequests(
          incoming: incoming, page: refresh ? 0 : list._page + 1);
      if (!_current(session) || list._generation != generation) return;
      final items = refresh ? <FriendRequestModel>[] : list._items;
      list._items = {
        for (final request in [...items, ...page.items]) request.id: request
      }.values.toList();
      list._page = page.currentPage;
      list._total = page.totalElements;
      list._hasMore = page.currentPage + 1 < page.totalPages;
    } catch (e) {
      if (!_current(session) || list._generation != generation) return;
      if (refresh) {
        list._error = _message(e);
      } else {
        list._moreError = _message(e);
      }
    } finally {
      if (_current(session) && list._generation == generation) {
        list._loading = list._loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<bool> send(int userId) =>
      _mutate(userId, () => _repository.sendRequest(userId));
  Future<bool> respond(
          {required int userId,
          required int requestId,
          required int version,
          required FriendRequestAction action}) =>
      _mutate(userId, () => _repository.respond(requestId, version, action));

  Future<bool> _mutate(
      int userId, Future<RelationshipModel> Function() operation) async {
    if (_disposed || isBusy(userId)) return false;
    final session = _session;
    _versions[userId] = (_versions[userId] ?? 0) + 1;
    _mutating.add(userId);
    _errors.remove(userId);
    notifyListeners();
    try {
      final result = await operation();
      if (!_current(session)) return false;
      if (result.userId != userId) {
        throw ApiException('Phản hồi quan hệ không khớp người dùng.');
      }
      _remember(result, force: true);
      if (detail?.requester.id == userId) {
        _detailGeneration++;
        detail = null;
        detailLoading = false;
        detailError = null;
      }
      // Remove confirmed transitions immediately; fresh lists also invalidate older in-flight pages.
      for (final list in [incoming, outgoing]) {
        list._items = list._items
            .where((r) => r.requester.id != userId && r.addressee.id != userId)
            .toList();
      }
      await refreshLists();
      return _current(session);
    } catch (e) {
      if (!_current(session)) return false;
      _errors[userId] = _message(e);
      if (e is ApiException && e.statusCode == 409) {
        if (detail?.requester.id == userId) {
          detail = null;
          detailError =
              'Lời mời đã thay đổi. Hãy mở danh sách lời mời mới nhất.';
        }
        _relationships.remove(userId);
        _errors[userId] =
            'Lời mời đã thay đổi. Vui lòng kiểm tra trạng thái mới.';
        try {
          final current = await _repository.getRelationship(userId);
          if (_current(session) && current.userId == userId) {
            _remember(current, force: true);
          }
        } catch (_) {
          if (_current(session)) {
            _errors[userId] =
                'Lời mời đã thay đổi. Chưa tải được trạng thái mới, vui lòng thử lại.';
          }
        }
        if (_current(session)) await refreshLists();
      }
      return false;
    } finally {
      if (_current(session)) {
        _mutating.remove(userId);
        notifyListeners();
      }
    }
  }

  void clear() {
    if (_disposed) return;
    _session++;
    _detailGeneration++;
    detail = null;
    detailError = null;
    detailLoading = false;
    _relationships.clear();
    _lastRelationshipChange = null;
    _errors.clear();
    _versions.clear();
    _loading.clear();
    _mutating.clear();
    incoming._clear();
    outgoing._clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    super.dispose();
  }
}
