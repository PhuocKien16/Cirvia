import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/content_workflow.dart';
import '../../../push/domain/push_models.dart';
import '../../../posts/domain/repositories/post_repository.dart';
import '../../../posts/domain/models/post_model.dart';

String workflowError(Object e) => e is ApiException
    ? e.message
    : 'Chưa kết nối được máy chủ. Vui lòng thử lại.';

class ContentInboxController extends ChangeNotifier {
  final ContentWorkflowRepository repository;
  final PushActivityRepository? activity;
  final PostRepository? posts;
  ContentInboxController(this.repository, {this.activity, this.posts});
  List<ActivityNotice> activities = [];
  bool activityLoading = false, activityHasMore = false;
  String? activityError;
  int _activityPage = -1, _countGeneration = 0;
  Future<void> refreshActivity({bool next = false}) async {
    if (activity == null ||
        _user == null ||
        activityLoading ||
        (next && !activityHasMore)) {
      return;
    }
    final n = _epoch;
    activityLoading = true;
    activityError = null;
    notifyListeners();
    try {
      final p = await activity!.activities(next ? _activityPage + 1 : 0);
      if (n != _epoch) return;
      activities = [if (next) ...activities, ...p.items];
      _activityPage = p.page;
      activityHasMore = p.page + 1 < p.totalPages;
    } catch (e) {
      if (n == _epoch) activityError = workflowError(e);
    } finally {
      if (n == _epoch) {
        activityLoading = false;
        notifyListeners();
      }
    }
  }

  Future<PostModel?> openActivity(ActivityNotice item) async {
    final n = _epoch;
    try {
      final post = await posts?.getPostById(item.postId);
      if (n != _epoch || post == null) return null;
      await activity!.readActivity(item.id);
      if (n != _epoch) return null;
      await Future.wait([refreshActivity(), loadCount()]);
      return n == _epoch ? post : null;
    } catch (e) {
      if (n == _epoch) {
        activityError = workflowError(e);
        notifyListeners();
      }
      return null;
    }
  }

  List<ContentNotice> items = [];
  int? unreadCount;
  int _epoch = 0, _page = -1;
  int? _user;
  bool loading = false, more = false, hasMore = false;
  String? error, countError;
  void bindSession(int? user) {
    if (_user == user) return;
    clear();
    _user = user;
  }

  void clear() {
    _epoch++;
    _countGeneration++;
    activities = [];
    activityHasMore = activityLoading = false;
    activityError = null;
    _activityPage = -1;
    _user = null;
    items = [];
    unreadCount = null;
    loading = more = hasMore = false;
    _page = -1;
    error = countError = null;
    notifyListeners();
  }

  Future<void> loadCount() async {
    if (_user == null) return;
    final n = _epoch, generation = ++_countGeneration;
    try {
      final count = await repository.unread();
      final activityCount =
          activity == null ? 0 : await activity!.unreadActivity();
      if (n == _epoch && generation == _countGeneration) {
        unreadCount = count + activityCount;
        countError = null;
      }
    } catch (e) {
      if (n == _epoch && generation == _countGeneration) {
        countError = workflowError(e);
      }
    }
    if (n == _epoch) notifyListeners();
  }

  Future<void> refresh({bool next = false}) async {
    if (_user == null || loading || more || (next && !hasMore)) return;
    final n = _epoch;
    loading = !next;
    more = next;
    error = null;
    notifyListeners();
    try {
      final p = await repository.notices(next ? _page + 1 : 0);
      if (n != _epoch) return;
      items = [if (next) ...items, ...p.items];
      _page = p.page;
      hasMore = p.page + 1 < p.totalPages;
    } catch (e) {
      if (n == _epoch) error = workflowError(e);
    } finally {
      if (n == _epoch) {
        loading = more = false;
        notifyListeners();
      }
    }
  }

  Future<bool> read(int id) async {
    final n = _epoch;
    try {
      await repository.markRead(id);
      if (n != _epoch) return false;
      await Future.wait([refresh(), loadCount()]);
      return n == _epoch;
    } catch (e) {
      if (n == _epoch) {
        error = workflowError(e);
        notifyListeners();
      }
      return false;
    }
  }
}

class OwnerDecisionController extends ChangeNotifier {
  final ContentWorkflowRepository repository;
  OwnerDecisionController(this.repository);
  List<OwnerDecision> items = [];
  OwnerDecision? selected;
  OwnerAppeal? appeal;
  final Map<String, Uint8List> images = {};
  Future<void> loadImages() async {
    final d = selected, n = _epoch;
    if (d == null) return;
    for (final url in d.images) {
      try {
        final bytes = await repository.image(url);
        if (n != _epoch || _disposed) return;
        images[url] = bytes;
        notifyListeners();
      } catch (_) {
        /* Access remains enforced; show an unavailable placeholder. */
      }
    }
  }

  bool loading = false, hasMore = false;
  String? error;
  int _epoch = 0, _page = -1;
  bool _disposed = false;
  String? _intent, _key;
  Future<void> load({int? id, bool next = false}) async {
    if (loading || _disposed) return;
    final n = ++_epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (id != null) {
        final d = await repository.decision(id);
        final a =
            d.appealId == null ? null : await repository.appeal(d.appealId!);
        if (n == _epoch) {
          selected = d;
          appeal = a;
          images.clear();
          await loadImages();
        }
      } else {
        final p = await repository.decisions(next ? _page + 1 : 0);
        if (n == _epoch) {
          items = [if (next) ...items, ...p.items];
          _page = p.page;
          hasMore = p.page + 1 < p.totalPages;
        }
      }
    } catch (e) {
      if (n == _epoch) error = workflowError(e);
    } finally {
      if (n == _epoch && !_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> submit(String reason) async {
    final d = selected;
    if (d == null ||
        !d.canAppeal ||
        loading ||
        reason.trim().isEmpty ||
        reason.trim().length > 1000) {
      return false;
    }
    final n = ++_epoch, intent = '${d.id}:${reason.trim()}';
    if (_intent != intent) {
      _intent = intent;
      _key = workflowRequestId();
    }
    loading = true;
    error = null;
    notifyListeners();
    bool ok = false;
    try {
      final a = await repository.submit(d.id, reason.trim(), _key!);
      if (n == _epoch) {
        appeal = a;
        selected = a.decision;
        _key = _intent = null;
        ok = true;
      }
    } catch (e) {
      if (n == _epoch) error = workflowError(e);
    } finally {
      if (n == _epoch && !_disposed) {
        loading = false;
        notifyListeners();
      }
    }
    return ok;
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    items = [];
    selected = null;
    appeal = null;
    images.clear();
    super.dispose();
  }
}
