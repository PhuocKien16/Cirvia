import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/models/password_recovery_challenge.dart';
import '../../domain/repositories/password_repository.dart';

enum PasswordRecoveryStep { email, code, password, completed }

class PasswordRecoveryController extends ChangeNotifier {
  final PasswordRepository _repository;
  final Future<void> Function() _onPasswordReset;
  final DateTime Function() _now;
  PasswordRecoveryController(this._repository,
      {required Future<void> Function() onPasswordReset,
      DateTime Function()? now})
      : _onPasswordReset = onPasswordReset,
        _now = now ?? DateTime.now;
  PasswordRecoveryStep _step = PasswordRecoveryStep.email;
  PasswordRecoveryChallenge? _challenge;
  PasswordResetGrant? _grant;
  DateTime? _receivedAt, _retryAt, _grantDeadline;
  String _email = '';
  String? _error;
  bool _busy = false, _disposed = false;
  PasswordRecoveryStep get step => _step;
  bool get isBusy => _busy;
  String? get error => _error;
  String? get message => _challenge?.message;
  String get maskedEmail {
    final separator = _email.indexOf('@');
    return separator < 1 ? '' : '${_email[0]}***${_email.substring(separator)}';
  }

  bool get grantExpired =>
      _grantDeadline != null && !_grantDeadline!.isAfter(_now());
  int get resendSeconds {
    if (_challenge == null || _receivedAt == null) return 0;
    final deadline = _receivedAt!
        .add(_challenge!.resendAvailableAt.difference(_challenge!.serverTime));
    final effective =
        _retryAt != null && _retryAt!.isAfter(deadline) ? _retryAt! : deadline;
    return (effective.difference(_now()).inMilliseconds / 1000)
        .ceil()
        .clamp(0, 3600);
  }

  Future<bool> request(String email) => _run(() async {
        final challenge = await _repository.requestPasswordReset(email);
        if (_disposed) return;
        _email = email.trim().toLowerCase();
        _accept(challenge);
        _step = PasswordRecoveryStep.code;
      });
  Future<bool> resend() {
    final id = _challenge?.id;
    if (id == null || resendSeconds > 0) return Future.value(false);
    return _run(() async {
      final challenge = await _repository.resendPasswordReset(id);
      if (!_disposed) _accept(challenge);
    });
  }

  Future<bool> verify(String otp) {
    final id = _challenge?.id;
    if (id == null || _step != PasswordRecoveryStep.code) {
      return Future.value(false);
    }
    return _run(() async {
      final grant =
          await _repository.verifyPasswordReset(requestId: id, otp: otp);
      if (_disposed) return;
      _grant = grant;
      _grantDeadline = _now().add(grant.expiresAt.difference(grant.serverTime));
      _step = PasswordRecoveryStep.password;
    });
  }

  Future<bool> reset(String newPassword) {
    final grant = _grant;
    if (grant == null ||
        grantExpired ||
        _step != PasswordRecoveryStep.password) {
      return Future.value(false);
    }
    return _run(() async {
      await _repository.resetPassword(
          resetToken: grant.token, newPassword: newPassword);
      await _onPasswordReset();
      if (_disposed) return;
      _grant = null;
      _challenge = null;
      _email = '';
      _grantDeadline = null;
      _step = PasswordRecoveryStep.completed;
    });
  }

  void editEmail() {
    if (_busy || _disposed) return;
    _grant = null;
    _challenge = null;
    _grantDeadline = _retryAt = _receivedAt = null;
    _email = '';
    _error = null;
    _step = PasswordRecoveryStep.email;
    notifyListeners();
  }

  void _accept(PasswordRecoveryChallenge challenge) {
    _challenge = challenge;
    _receivedAt = _now();
    _retryAt = null;
    _grant = null;
    _grantDeadline = null;
  }

  Future<bool> _run(Future<void> Function() operation) async {
    if (_busy || _disposed) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await operation();
      return !_disposed;
    } catch (error) {
      if (!_disposed) {
        _error = error is ApiException
            ? error.message
            : 'Chưa thể hoàn tất yêu cầu. Vui lòng thử lại.';
        if (error is ApiException && error.retryAfterSeconds != null) {
          _retryAt = _now().add(Duration(seconds: error.retryAfterSeconds!));
        }
      }
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _grant = null;
    _challenge = null;
    _email = '';
    super.dispose();
  }
}
