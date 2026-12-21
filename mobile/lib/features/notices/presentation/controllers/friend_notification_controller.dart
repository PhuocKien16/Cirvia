import 'dart:async';
import '../../../appeals/presentation/controllers/content_workflow_controller.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../domain/models/friend_notification_model.dart';
import '../../domain/repositories/friend_notification_repository.dart';

class FriendNotificationController extends ChangeNotifier {
  final FriendNotificationRepository _repository;
  final FriendRequestController _relationships;
  final ContentInboxController? content;
  FriendNotificationController(this._repository, this._relationships,
      {this.content}) {
    content?.addListener(_contentChanged);
    _revision = _relationships.relationshipRevision;
    _relationships.addListener(_relationshipChanged);
  }
  List<FriendNotificationModel> _items = [];
  final _reading = <int>{};
  Future<void>? _countTask, _refreshTask;
  bool _countAgain = false;
  int _session = 0,
      _generation = 0,
      _countGeneration = 0,
      _revision = 0,
      _page = -1;
  int? _friendUnreadCount;
  int? get unreadCount => content == null
      ? _friendUnreadCount
      : _friendUnreadCount == null ||
              content!.unreadCount == null ||
              content!.countError != null
          ? null
          : _friendUnreadCount! + content!.unreadCount!;
  void _contentChanged() {
    if (!_disposed) notifyListeners();
  }

  bool loading = false, loadingMore = false, hasMore = false;
  bool _disposed = false, _initialized = false;
  String? error, moreError, countError, actionError;
  List<FriendNotificationModel> get items => List.unmodifiable(_items);
  bool isReading(int id) => _reading.contains(id);
  bool _current(int session) => !_disposed && session == _session;
  String _message(Object e) =>
      e is ApiException && e.code?.startsWith('NETWORK') != true
          ? e.message
          : 'Không thể tải thông báo. Vui lòng kiểm tra mạng và thử lại.';
  void _relationshipChanged() {
    if (_disposed || _revision == _relationships.relationshipRevision) return;
    _revision = _relationships.relationshipRevision;
    if (_initialized) {
      unawaited(refresh(force: true));
    }
    unawaited(loadCount(force: true));
  }

  Future<void> loadCount({bool force = false}) {
    if (_disposed) return Future.value();
    // The system badge includes both inboxes. Await both snapshots before completing.
    final contentTask = content?.loadCount() ?? Future<void>.value();
    final current = _countTask;
    if (current != null) {
      if (force) {
        // The old read may predate a committed read/relationship action. Queue one fresh read.
        _countAgain = true;
        _countGeneration++;
      }
      return Future.wait<void>([current, contentTask]).then((_) {});
    }
    final session = _session;
    late final Future<void> task;
    task = Future.wait<void>([_loadCount(session), contentTask])
        .then((_) {})
        .whenComplete(() {
      if (identical(_countTask, task)) _countTask = null;
    });
    _countTask = task;
    return task;
  }

  Future<void> _loadCount(int session) async {
    do {
      _countAgain = false;
      final generation = ++_countGeneration;
      try {
        final count = await _repository.unreadCount();
        if (_current(session) && generation == _countGeneration) {
          _friendUnreadCount = count;
          countError = null;
        }
      } catch (e) {
        if (_current(session) && generation == _countGeneration) {
          countError = _message(e);
        }
      }
      if (!_current(session)) return;
      if (generation == _countGeneration) notifyListeners();
    } while (_countAgain);
  }

  Future<void> refresh({bool force = false}) {
    if (_disposed) return Future.value();
    final current = _refreshTask;
    if (!force && current != null) return current;
    late final Future<void> task;
    task = _load(refresh: true).whenComplete(() {
      if (identical(_refreshTask, task)) _refreshTask = null;
    });
    _refreshTask = task;
    return task;
  }

  Future<void> loadMore() => _load(refresh: false);
  Future<void> _load({required bool refresh}) async {
    if (_disposed || (!refresh && (loading || loadingMore || !hasMore))) return;
    _initialized = true;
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
      final result =
          await _repository.getNotifications(page: refresh ? 0 : _page + 1);
      if (!_current(session) || generation != _generation) return;
      _items = {
        for (final n in [
          ...(refresh ? <FriendNotificationModel>[] : _items),
          ...result.items
        ])
          n.id: n
      }.values.toList();
      _page = result.currentPage;
      hasMore = _page + 1 < result.totalPages;
    } catch (e) {
      if (!_current(session) || generation != _generation) return;
      if (refresh) {
        error = _message(e);
      } else {
        moreError = _message(e);
      }
    } finally {
      if (_current(session) && generation == _generation) {
        loading = loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<bool> markRead(int id) async {
    if (_disposed || !_reading.add(id)) return false;
    final session = _session;
    actionError = null;
    notifyListeners();
    try {
      await _repository.markRead(id);
      if (!_current(session)) return false;
      await Future.wait([refresh(force: true), loadCount(force: true)]);
      return _current(session);
    } catch (e) {
      if (_current(session)) actionError = _message(e);
      return false;
    } finally {
      if (_current(session)) {
        _reading.remove(id);
        notifyListeners();
      }
    }
  }

  void clear() {
    if (_disposed) return;
    _session++;
    _generation++;
    _countGeneration++;
    _countTask = _refreshTask = null;
    _countAgain = false;
    _items = [];
    _reading.clear();
    _page = -1;
    _friendUnreadCount = null;
    loading = loadingMore = hasMore = _initialized = false;
    error = moreError = countError = actionError = null;
    _revision = _relationships.relationshipRevision;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _session++;
    _relationships.removeListener(_relationshipChanged);
    content?.removeListener(_contentChanged);
    super.dispose();
  }
}
