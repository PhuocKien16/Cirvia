import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/models/user_search_model.dart';
import '../../domain/repositories/user_search_repository.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';

class UserSearchController extends ChangeNotifier {
  final UserSearchRepository _repository;
  final Duration debounceDuration;
  final FriendRequestController? relationships;
  final _restricted = <int>{};
  int _relationshipRevision = 0;
  UserSearchController(this._repository,
      {this.debounceDuration = const Duration(milliseconds: 400),
      this.relationships}) {
    _relationshipRevision = relationships?.relationshipRevision ?? 0;
    relationships?.addListener(_onRelationshipChange);
  }

  void _onRelationshipChange() {
    if (_disposed ||
        _relationshipRevision == relationships?.relationshipRevision) {
      return;
    }
    _relationshipRevision = relationships!.relationshipRevision;
    final change = relationships!.lastRelationshipChange;
    if (change == null) return;
    final changed = change.state == RelationshipState.unavailable
        ? _restricted.add(change.userId)
        : _restricted.remove(change.userId);
    if (!changed) return;
    _generation++;
    _users = _users.where((u) => u.id != change.userId).toList();
    _isLoadingMore = false;
    notifyListeners();
    if (canSearch) unawaited(refresh());
  }

  Timer? _debounce;
  int _generation = 0;
  bool _disposed = false;
  String _query = '';
  List<UserSearchModel> _users = [];
  int _page = -1;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _moreError;

  String get query => _query;
  List<UserSearchModel> get users => List.unmodifiable(_users);
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get error => _error;
  String? get moreError => _moreError;
  bool get canSearch => _query.length >= 2 && _query.length <= 50;

  void setQuery(String value) {
    final next = value.trim();
    if (_disposed || next == _query) return;
    _debounce?.cancel();
    _generation++; // Invalidate in-flight responses immediately, before debounce.
    _query = next;
    _users = [];
    _page = -1;
    _hasMore = false;
    _isLoadingMore = false;
    _moreError = null;
    _error = next.length > 50 ? 'Từ khóa tối đa 50 ký tự.' : null;
    _isLoading = canSearch;
    notifyListeners();
    if (canSearch) {
      _debounce = Timer(debounceDuration, refresh);
    }
  }

  Future<void> refresh() async {
    if (_disposed || !canSearch) return;
    _debounce?.cancel();
    final generation = ++_generation;
    _isLoading = true;
    _isLoadingMore = false;
    _moreError = null;
    _error = null;
    notifyListeners();
    try {
      final result = await _repository.searchUsers(_query);
      if (!_isCurrent(generation)) return;
      final seen = <int>{};
      _users = result.items.where((u) => seen.add(u.id)).toList();
      _page = result.currentPage;
      _hasMore = _page + 1 < result.totalPages;
    } catch (e) {
      if (!_isCurrent(generation)) return;
      _error = _message(e);
    } finally {
      if (_isCurrent(generation)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_disposed || _isLoading || _isLoadingMore || !_hasMore || !canSearch) {
      return;
    }
    final generation = _generation;
    _isLoadingMore = true;
    _moreError = null;
    notifyListeners();
    try {
      final result = await _repository.searchUsers(_query, page: _page + 1);
      if (!_isCurrent(generation)) return;
      final seen = _users.map((u) => u.id).toSet();
      _users = [..._users, ...result.items.where((u) => seen.add(u.id))];
      _page = result.currentPage;
      _hasMore = _page + 1 < result.totalPages;
    } catch (e) {
      if (!_isCurrent(generation)) return;
      _moreError = _message(e);
    } finally {
      if (_isCurrent(generation)) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  bool _isCurrent(int generation) => !_disposed && generation == _generation;
  String _message(Object e) => e is ApiException
      ? e.message
      : 'Không thể tìm kiếm người dùng. Vui lòng thử lại.';

  void clear() {
    if (_disposed) return;
    _debounce?.cancel();
    _generation++;
    _query = '';
    _restricted.clear();
    _relationshipRevision = relationships?.relationshipRevision ?? 0;
    _users = [];
    _page = -1;
    _hasMore = false;
    _isLoading = false;
    _isLoadingMore = false;
    _error = null;
    _moreError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    relationships?.removeListener(_onRelationshipChange);
    _disposed = true;
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }
}
