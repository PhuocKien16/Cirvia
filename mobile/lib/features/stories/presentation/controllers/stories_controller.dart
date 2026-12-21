import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../domain/story_models.dart';
import '../../domain/story_repository.dart';

class StoriesController extends ChangeNotifier {
  final StoryRepository repository;
  StoriesController(this.repository);
  int? userId;
  int epoch = 0, _revision = 0;
  bool loading = false, loadingMore = false, _disposed = false;
  String? error, nextCursor;
  StoryGroup? own;
  final List<StoryGroup> items = [];
  final Stopwatch _watch = Stopwatch()..start();
  Duration _serverAnchor = Duration.zero;
  DateTime? _serverNow;
  Timer? _expiry;
  DateTime? get estimatedServerNow =>
      _serverNow?.add(_watch.elapsed - _serverAnchor);
  void bindSession(int? user) {
    clear();
    userId = user;
    if (user != null) unawaited(load());
  }

  void clear() {
    epoch++;
    _revision++;
    userId = null;
    own = null;
    items.clear();
    nextCursor = error = null;
    loading = loadingMore = false;
    _serverNow = null;
    _expiry?.cancel();
    if (!_disposed) notifyListeners();
  }

  Future<void> load({bool more = false}) async {
    if (userId == null ||
        _disposed ||
        (more && (loading || loadingMore || nextCursor == null))) {
      return;
    }
    final revision = more ? _revision : ++_revision,
        session = epoch,
        start = _watch.elapsed;
    if (more) {
      loadingMore = true;
    } else {
      loading = true;
      items.clear();
      own = null;
      nextCursor = null;
    }
    error = null;
    notifyListeners();
    try {
      final page = await repository.feed(cursor: more ? nextCursor : null);
      if (_disposed || session != epoch || revision != _revision) return;
      // Subtract the full request time for a conservative, monotonic expiry estimate.
      _serverNow = page.serverNow.add(_watch.elapsed - start);
      _serverAnchor = _watch.elapsed;
      own = page.own;
      nextCursor = page.nextCursor;
      for (final group in page.items) {
        items.removeWhere((g) => g.author.userId == group.author.userId);
        items.add(group);
      }
      _expire();
      _expiry?.cancel();
      _expiry = Timer.periodic(const Duration(seconds: 1), (_) => _expire());
    } catch (_) {
      if (session == epoch && revision == _revision) {
        error = 'Chưa tải được tin. Vui lòng thử lại.';
      }
    } finally {
      if (!_disposed && session == epoch && revision == _revision) {
        loading = loadingMore = false;
        notifyListeners();
      }
    }
  }

  void _expire() {
    final now = estimatedServerNow;
    if (now == null || _disposed) return;
    var changed = false;
    StoryGroup trim(StoryGroup group) {
      final refs =
          group.stories.where((s) => s.expiresAt.isAfter(now)).toList();
      changed = changed || refs.length != group.stories.length;
      return StoryGroup(group.author, refs);
    }

    if (own != null) own = trim(own!);
    final fresh = items.map(trim).where((g) => g.stories.isNotEmpty).toList();
    if (changed) {
      items
        ..clear()
        ..addAll(fresh);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    _revision++;
    super.dispose();
  }
}
