import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_exception.dart';
import '../domain/reaction.dart';
import '../domain/reactor.dart';
import 'reaction_controller.dart';

class ReactorListController extends ChangeNotifier {
  final ReactionController reactions;
  final ReactionTarget target;
  final int pageSize;
  late final int _session;
  late (int, int) _revision;
  bool _disposed = false, _initialized = false, _ended = false;
  late bool _accessDenied;
  bool loading = false, loadingMore = false, _waiting = false;
  int _generation = 0, _page = -1;
  ReactionType? type;
  List<Reactor> _items = [];
  List<Reactor> get items => List.unmodifiable(_items);
  VisibleReactionSummary? summary;
  String? error, moreError;
  int totalElements = 0, _pages = 0;
  bool get hasMore => !_ended && _page >= 0 && _page + 1 < _pages;
  bool get canRetry => !_ended && reactions.userId != null;

  ReactorListController(this.reactions, this.target, {this.pageSize = 20}) {
    if (pageSize < 1 || pageSize > 50) throw ArgumentError('Invalid page size');
    _session = reactions.sessionRevision;
    _revision = reactions.revisionFor(target);
    _accessDenied = reactions.denied(target);
    reactions.addListener(_changed);
  }
  bool _current(int generation) =>
      !_disposed &&
      !_ended &&
      _session == reactions.sessionRevision &&
      reactions.userId != null &&
      generation == _generation;

  void _clearData() {
    _items = [];
    summary = null;
    totalElements = 0;
    _pages = 0;
    _page = -1;
    loading = loadingMore = false;
    moreError = null;
  }

  void _changed() {
    if (_disposed) return;
    if (_session != reactions.sessionRevision || reactions.userId == null) {
      _ended = true;
      _generation++;
      _clearData();
      error = 'Phiên đã thay đổi. Vui lòng mở lại danh sách.';
      notifyListeners();
      return;
    }
    final next = reactions.revisionFor(target);
    if (reactions.denied(target)) {
      if (!_accessDenied || next != _revision) _deny();
      return;
    }
    _accessDenied = false;
    if (next != _revision || _waiting) {
      _revision = next;
      if (!_initialized) return;
      unawaited(refresh());
    }
  }

  void _deny() {
    _accessDenied = true;
    _revision = reactions.revisionFor(target);
    _generation++;
    _clearData();
    error = 'Nội dung không còn khả dụng để xem cảm xúc.';
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await refresh();
  }

  Future<void> select(ReactionType? next) async {
    if (type == next || _ended || _disposed) return;
    type = next;
    await refresh(keepSummary: true);
  }

  Future<void> refresh({bool keepSummary = false}) async {
    if (_ended || _disposed) return;
    if (_session != reactions.sessionRevision || reactions.userId == null) {
      _changed();
      return;
    }
    final previous = summary;
    _generation++;
    _clearData();
    error = null;
    if (keepSummary) summary = previous;
    _waiting = reactions.busy(target);
    loading = true;
    notifyListeners();
    if (_waiting) return;
    await _load(0);
  }

  Future<void> loadMore() async {
    if (_disposed || _ended || loading || loadingMore || !hasMore) return;
    loadingMore = true;
    moreError = null;
    notifyListeners();
    await _load(_page + 1);
  }

  bool _sameCounts(VisibleReactionSummary a, VisibleReactionSummary b) =>
      a.totalCount == b.totalCount &&
      ReactionType.values.every((t) => a.counts[t] == b.counts[t]);

  Future<void> _load(int page) async {
    final generation = _generation, selected = type;
    try {
      final result = await reactions.repository
          .reactors(target, type: selected, page: page, size: pageSize);
      if (!_current(generation)) return;
      if (selected != null && result.visibleSummary.counts[selected] == 0) {
        type = null;
        await refresh();
        return;
      }
      if (page > 0 &&
          summary != null &&
          !_sameCounts(summary!, result.visibleSummary)) {
        await refresh();
        return;
      }
      reactions.acceptReadAccess(target);
      if (!_current(generation)) return;
      final byUser = <int, Reactor>{
        if (page > 0)
          for (final user in _items) user.userId: user
      };
      for (final user in result.items) {
        byUser[user.userId] = user;
      }
      _items = byUser.values.toList()
        ..sort((a, b) => a.userId.compareTo(b.userId));
      summary = result.visibleSummary;
      totalElements = result.totalElements;
      _pages = result.totalPages;
      _page = page;
      error = moreError = null;
    } catch (e) {
      if (!_current(generation)) return;
      if (e is ApiException && [401, 403, 404].contains(e.statusCode)) {
        reactions.revokeAccess(target);
        return;
      }
      const message = 'Chưa tải được người bày tỏ cảm xúc. Vui lòng thử lại.';
      if (page == 0) {
        _clearData();
        error = message;
      } else {
        moreError = message;
      }
    } finally {
      if (_current(generation)) {
        loading = loadingMore = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    reactions.removeListener(_changed);
    super.dispose();
  }
}
