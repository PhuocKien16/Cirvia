import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../posts/domain/repositories/post_repository.dart';
import '../domain/push_models.dart';

class PushController extends ChangeNotifier {
  final PushPlatform platform;
  final PushPreferences preferences;
  final PushRepository repository;
  final PostRepository posts;
  final Future<void> Function() refreshInApp;
  PushController(
      {required this.platform,
      required this.preferences,
      required this.repository,
      required this.posts,
      required this.refreshInApp});
  Future<void> Function(PushNavigation)? navigate;
  Future<bool> Function()? askPermission;
  void Function(String)? showNotice;
  bool configured = false, optedIn = false, busy = false;
  PushPermission systemPermission = PushPermission.unavailable;
  String status = 'Chưa bật thông báo đẩy.';
  int? _user;
  int _epoch = 0, _sessionRevision = -1;
  bool _disposed = false;
  bool _needsPermissionChoice = false, _offeringPermission = false;
  Future<void> _queue = Future.value();
  PushEnvelope? _pending;
  final _seen = <int>{}, _opened = <int>{};
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Future<void> initialize() async {
    _subscriptions.add(platform.foreground.listen((e) {
      if (e.recipientId == _user && _seen.add(e.eventId)) {
        if (_seen.length > 512) _seen.remove(_seen.first);
        unawaited(refreshInApp());
      }
    }));
    _subscriptions.add(platform.taps.listen((e) {
      _pending = e;
      unawaited(openPending());
    }));
    _subscriptions.add(platform.tokenChanges.listen((_) {
      synchronize();
    }));
    try {
      final choice = await preferences.enabled();
      _needsPermissionChoice = choice == null;
      optedIn = choice ?? false;
      configured = await platform.initialize();
      status = configured
          ? 'Thông báo đẩy chưa được bật.'
          : 'Thông báo đẩy chưa được cấu hình trên bản ứng dụng này.';
      synchronize();
    } catch (_) {
      status = 'Chưa thể khởi tạo thông báo đẩy.';
    }
    if (!_disposed) notifyListeners();
  }

  void bindSession(int? user, int revision) {
    if (_user == user && _sessionRevision == revision) return;
    final previous = _user;
    _user = user;
    _sessionRevision = revision;
    _epoch++;
    _seen.clear();
    _opened.clear();
    if (previous != null && previous != user) {
      _pending = null;
      _queue = _queue.then((_) async {
        try {
          await platform.deleteToken();
        } catch (_) {}
      });
    }
    synchronize();
    unawaited(openPending());
  }

  void synchronize() {
    final n = _epoch;
    _queue = _queue.then((_) => _sync(n)).catchError((Object _) {
      if (n == _epoch && !_disposed) {
        status = optedIn
            ? 'Chưa thể đồng bộ thông báo. Thử lại khi có mạng.'
            : 'Đã tắt trong ứng dụng; cần mạng để xác nhận thu hồi trên máy chủ.';
        notifyListeners();
      }
    }).then((_) {
      unawaited(offerPermission());
    });
  }

  Future<void> offerPermission() async {
    if (!configured ||
        !_needsPermissionChoice ||
        _offeringPermission ||
        busy ||
        _user == null ||
        askPermission == null ||
        _disposed) {
      return;
    }
    final n = _epoch;
    _offeringPermission = true;
    try {
      final accepted = await askPermission!();
      if (!_current(n)) return;
      _needsPermissionChoice = false;
      await setEnabled(accepted);
    } catch (_) {
      if (_current(n)) {
        status = 'Chưa thể bật thông báo. Bạn có thể thử lại trong Cài đặt.';
        notifyListeners();
      }
    } finally {
      _offeringPermission = false;
    }
  }

  bool _current(int n) => !_disposed && n == _epoch && _user != null;
  Future<void> _sync(int n) async {
    if (!_current(n) || !configured) return;
    final permission = await platform.permission();
    if (!_current(n)) return;
    systemPermission = permission;
    if (!optedIn || permission != PushPermission.granted) {
      await repository.revoke(await preferences.installation());
      if (!_current(n)) return;
      status = permission == PushPermission.denied
          ? 'Android chưa cho phép thông báo. Có thể bật trong Cài đặt hệ thống.'
          : 'Đã tắt thông báo đẩy trên thiết bị.';
      notifyListeners();
      return;
    }
    final token = await platform.token();
    if (!_current(n)) return;
    if (token == null || token.isEmpty) {
      status =
          'Chưa nhận được token thiết bị. Kiểm tra Google Play services và mạng.';
      notifyListeners();
      return;
    }
    final installation = await preferences.installation();
    if (!_current(n)) return;
    await repository.register(installation, token);
    if (!_current(n)) return;
    final deliveryReady = await repository.deliveryConfigured();
    if (!_current(n)) return;
    status = deliveryReady
        ? 'Đã đăng ký nhận thông báo trên thiết bị này.'
        : 'Thiết bị đã đăng ký; máy chủ chưa cấu hình gửi thông báo đẩy.';
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    final n = _epoch;
    try {
      if (!configured) {
        status =
            'Cần cấu hình Firebase cho bản Android trước khi bật thông báo.';
        return;
      }
      _needsPermissionChoice = false;
      if (value) {
        systemPermission = await platform.permission(request: true);
      }
      if (value && systemPermission != PushPermission.granted) {
        optedIn = false;
        await preferences.setEnabled(false);
        if (_current(n)) {
          await repository.revoke(await preferences.installation());
        }
        status =
            'Android chưa cho phép thông báo. Bạn vẫn xem thông báo trong ứng dụng.';
        return;
      }
      optedIn = value;
      await preferences.setEnabled(value);
      if (!value) {
        try {
          await platform.deleteToken();
        } catch (_) {/* Still revoke the server registration below. */}
      }
      synchronize();
      await _queue;
    } catch (_) {
      status = value
          ? 'Chưa thể bật thông báo. Vui lòng thử lại.'
          : 'Đã tắt trong ứng dụng; cần mạng để xác nhận thu hồi trên máy chủ.';
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> openPending() async {
    final e = _pending, n = _epoch, user = _user;
    if (e == null || user == null || navigate == null || _disposed) return;
    if (e.recipientId != user) {
      _pending = null;
      return;
    }
    if (!_opened.add(e.eventId)) {
      _pending = null;
      return;
    }
    _pending = null;
    try {
      final r = await repository.resolve(e.eventId);
      if (!_current(n)) return;
      PushNavigation destination;
      switch (r.kind) {
        case 'CHAT':
          destination = PushNavigation('/chat-conversation', r.referenceId);
        case 'DECISION':
          destination = PushNavigation('/content-decision', r.referenceId);
        case 'NOTIFICATIONS':
          destination = PushNavigation(
              e.kind == 'FRIEND' ? '/friend-requests' : '/notifications');
        case 'POST':
          final post = await posts.getPostById(r.referenceId);
          if (!_current(n)) return;
          destination = PushNavigation(
              '/post-detail', (post: post, showComments: r.commentId != null));
        default:
          throw StateError('Unsupported destination');
      }
      if (_current(n)) {
        await refreshInApp();
        if (_current(n)) await navigate!(destination);
      }
    } catch (_) {
      if (_current(n)) {
        showNotice
            ?.call('Thông báo không còn khả dụng hoặc bạn cần đăng nhập lại.');
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _pending = null;
    super.dispose();
  }
}
