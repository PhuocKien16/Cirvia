import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/session/session_manager.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthController extends ChangeNotifier {
  final AuthRepository _authRepository;
  final SessionManager _sessionManager;
  final ApiClient? _apiClient;
  final VoidCallback? onSessionCleared;
  late final Future<void> Function() _authFailureHandler;

  UserModel? _currentUser;
  int _identityVersion = 0;
  bool _disposed = false;
  bool _isLoading = false;
  bool _isRestoring = true;
  bool _isLoggingOut = false;
  bool _isClearingSession = false;
  bool _hasStoredSession = false;
  bool _sessionCleanupFailed = false;
  String? _errorMessage;
  String? _restoreError;
  String? _sessionNotice;
  DateTime? _lastVerifiedAt;
  Future<void>? _endingSession;
  Future<bool>? _restoration;
  Future<void>? _identityRefresh;
  int? _refreshVersion;

  AuthController({
    required AuthRepository authRepository,
    required SessionManager sessionManager,
    ApiClient? apiClient,
    this.onSessionCleared,
  })  : _authRepository = authRepository,
        _sessionManager = sessionManager,
        _apiClient = apiClient {
    _authFailureHandler = invalidateSession;
    _apiClient?.onAuthenticationFailure = _authFailureHandler;
  }

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isRestoring => _isRestoring;
  bool get isLoggingOut => _isLoggingOut;
  bool get isClearingSession => _isClearingSession;
  bool get hasStoredSession => _hasStoredSession;
  bool get sessionCleanupFailed => _sessionCleanupFailed;
  String? get errorMessage => _errorMessage;
  String? get restoreError => _restoreError;
  String? get sessionNotice => _sessionNotice;
  String? takeSessionNotice() {
    final notice = _sessionNotice;
    _sessionNotice = null;
    return notice;
  }

  DateTime? get lastVerifiedAt => _lastVerifiedAt;
  bool get isAuthenticated => currentUser != null && !_isLoggingOut;

  bool _current(int version) => !_disposed && version == _identityVersion;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void updateCurrentUser(UserModel user) {
    if (_currentUser?.id != user.id || _isLoggingOut) return;
    _currentUser = user;
    _notify();
  }

  Future<void> refreshCurrentUser() {
    final id = _currentUser?.id;
    if (id == null || _isLoggingOut) {
      return Future.error(StateError('Phiên đăng nhập đã kết thúc.'));
    }
    final pending = _identityRefresh;
    if (pending != null && _refreshVersion == _identityVersion) return pending;
    final version = _identityVersion;
    _refreshVersion = version;
    late final Future<void> refresh;
    refresh = _refreshUser(version, id).whenComplete(() {
      if (identical(_identityRefresh, refresh)) _identityRefresh = null;
    });
    _identityRefresh = refresh;
    return refresh;
  }

  Future<void> _refreshUser(int version, int id) async {
    try {
      final user = await _authRepository.getCurrentUser();
      if (!_current(version)) throw StateError('Phiên đăng nhập đã thay đổi.');
      if (id != user.id || user.status != UserStatus.active) {
        await invalidateSession();
        throw StateError('Phiên đăng nhập không còn hợp lệ.');
      }
      _currentUser = user;
      _lastVerifiedAt = DateTime.now();
      _notify();
    } on ApiException catch (error) {
      if (_current(version) &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        await invalidateSession();
      }
      rethrow;
    }
  }

  Future<bool> restoreSession() {
    final pending = _restoration;
    if (pending != null) return pending;
    late final Future<bool> restoration;
    restoration = _restoreSession().whenComplete(() {
      if (identical(_restoration, restoration)) _restoration = null;
    });
    _restoration = restoration;
    return restoration;
  }

  Future<bool> _restoreSession() async {
    final ending = _endingSession;
    if (ending != null) {
      await ending;
      return false;
    }
    if (_isLoading || _sessionCleanupFailed || _disposed) return false;
    final version = _identityVersion;
    _isRestoring = true;
    _restoreError = null;
    _notify();
    try {
      final token = await _sessionManager.getToken();
      if (!_current(version)) return false;
      if (token == null || token.isEmpty) {
        _hasStoredSession = false;
        return false;
      }
      _hasStoredSession = true;
      _apiClient?.setAuthToken(token);
      final user = await _authRepository.getCurrentUser();
      if (!_current(version)) return false;
      if (user.status != UserStatus.active) {
        await invalidateSession();
        return false;
      }
      _currentUser = user;
      _lastVerifiedAt = DateTime.now();
      return true;
    } catch (error) {
      if (!_current(version)) return false;
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        await invalidateSession();
      } else {
        // Offline is not an authentication verdict. Retain the saved credential
        // and require a successful /auth/me check before showing private pages.
        _restoreError = error is ApiException
            ? error.message
            : 'Không thể đọc hoặc kiểm tra phiên đã lưu. Vui lòng thử lại.';
      }
      return false;
    } finally {
      if (_current(version)) {
        _isRestoring = false;
        _notify();
      }
    }
  }

  Future<bool> login(String email, String password, {bool rememberMe = true}) =>
      _authenticate(email, password, rememberMe: rememberMe);

  Future<bool> _authenticate(String email, String password,
      {required bool rememberMe}) async {
    if (_disposed || _isLoading || _isLoggingOut || _sessionCleanupFailed) {
      return false;
    }
    final version = ++_identityVersion;
    _isLoading = true;
    _isRestoring = false;
    _errorMessage = _restoreError = _sessionNotice = null;
    _currentUser = null;
    _lastVerifiedAt = null;
    _apiClient?.clearAuthToken();
    onSessionCleared?.call();
    _notify();
    try {
      _sessionCleanupFailed = true;
      await _sessionManager.clearSession();
      if (!_current(version)) return false;
      _sessionCleanupFailed = false;
      _hasStoredSession = false;
      final session =
          await _authRepository.login(email: email, password: password);
      if (!_current(version)) return false;
      if (session.user.status != UserStatus.active) {
        throw ApiException('Tài khoản không thể đăng nhập lúc này.');
      }
      if (rememberMe) {
        await _sessionManager.saveSession(
            token: session.token,
            userId: session.user.id,
            role: session.user.role.name);
      }
      if (!_current(version)) return false;
      _apiClient?.setAuthToken(session.token);
      _currentUser = session.user;
      _hasStoredSession = rememberMe;
      _lastVerifiedAt = DateTime.now();
      return true;
    } catch (error) {
      if (!_current(version)) return false;
      _errorMessage = error is ApiException
          ? error.message
          : 'Không thể đăng nhập hoặc lưu phiên an toàn. Vui lòng thử lại.';
      return false;
    } finally {
      if (_current(version)) {
        _isLoading = false;
        _notify();
      }
    }
  }

  Future<void> logout() =>
      _endSession(revoke: true, notice: 'Bạn đã đăng xuất.');

  Future<void> completePasswordUpdate({int? expectedUserId}) {
    // A late response for account A must not clear a new account B's session.
    if (_currentUser?.id != expectedUserId) return Future.value();
    return _endSession(
        revoke: false,
        notice: 'Mật khẩu đã được cập nhật. Vui lòng đăng nhập lại.');
  }

  Future<void> invalidateSession() => _endSession(
      revoke: false,
      notice:
          'Phiên đăng nhập đã hết hạn hoặc không còn hợp lệ. Vui lòng đăng nhập lại.');

  Future<void> retrySessionCleanup() =>
      _endSession(revoke: false, notice: 'Đã đăng xuất trên thiết bị này.');

  Future<void> _endSession({required bool revoke, required String notice}) {
    final pending = _endingSession;
    if (pending != null) return pending;
    if (_disposed) return Future.value();
    final completer = Completer<void>();
    _endingSession = completer.future;
    unawaited(_finishSession(revoke: revoke, notice: notice).then((_) {
      _endingSession = null;
      completer.complete();
    }, onError: (Object error, StackTrace stack) {
      _endingSession = null;
      completer.completeError(error, stack);
    }));
    return completer.future;
  }

  Future<void> _finishSession(
      {required bool revoke, required String notice}) async {
    _identityVersion++;
    _isLoggingOut = true;
    _isClearingSession = true;
    _isRestoring = false;
    _isLoading = false;
    _currentUser = null;
    _hasStoredSession = false;
    _lastVerifiedAt = null;
    _errorMessage = _restoreError = null;
    _sessionNotice = notice;
    // Start revocation with the old bearer, then erase local state immediately.
    final remote = revoke
        ? _authRepository.logout().then<bool>((_) => true,
            onError: (Object _, StackTrace __) => false)
        : Future.value(true);
    _apiClient?.clearAuthToken();
    onSessionCleared?.call();
    _notify();
    try {
      await _sessionManager.clearSession();
      _sessionCleanupFailed = false;
    } catch (_) {
      _sessionCleanupFailed = true;
    }
    _isClearingSession = false;
    _notify();
    final revoked = await remote;
    if (!revoked) {
      _sessionNotice =
          'Đã đăng xuất trên thiết bị này. Chưa thể xác nhận thu hồi phiên trên máy chủ.';
    }
    if (_sessionCleanupFailed) {
      _sessionNotice =
          'Không thể xóa phiên đã lưu trên thiết bị. Vui lòng thử lại đăng xuất.';
    }
    _isLoggingOut = false;
    _notify();
  }

  Future<HealthModel> checkHealth() => _authRepository.checkHealth();

  @override
  void dispose() {
    _disposed = true;
    _identityVersion++;
    if (_apiClient?.onAuthenticationFailure == _authFailureHandler) {
      _apiClient?.onAuthenticationFailure = null;
    }
    super.dispose();
  }
}
