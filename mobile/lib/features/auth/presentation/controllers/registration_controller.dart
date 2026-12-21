import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/models/registration_challenge.dart';
import '../../domain/repositories/auth_repository.dart';

class RegistrationController extends ChangeNotifier {
  final AuthRepository _repository;
  final DateTime Function() _now;
  RegistrationController(this._repository, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  RegistrationChallenge? _challenge;
  DateTime? _receivedAt;
  DateTime? _retryAt;
  bool _busy = false;
  bool _disposed = false;
  int _version = 0;
  String? _error;
  RegistrationChallenge? get challenge => _challenge;
  bool get isBusy => _busy;
  String? get error => _error;
  int get resendSeconds {
    final challenge = _challenge;
    if (challenge == null || _receivedAt == null) return 0;
    final deadline = _receivedAt!
        .add(challenge.resendAvailableAt.difference(challenge.serverTime));
    final effective =
        _retryAt != null && _retryAt!.isAfter(deadline) ? _retryAt! : deadline;
    return (effective.difference(_now()).inMilliseconds / 1000)
        .ceil()
        .clamp(0, 3600);
  }

  Future<bool> register(
          {required String email,
          required String password,
          required String displayName}) =>
      _run(() async {
        _accept(await _repository.register(
            email: email, password: password, displayName: displayName));
      },
          timeoutMessage:
              'Chưa nhận được phản hồi từ máy chủ. Nếu OTP đã đến nhưng chưa mở được màn xác thực, hãy chờ mã cũ hết hạn (5 phút) rồi đăng ký lại.');

  Future<bool> verify(String otp) {
    final id = _challenge?.id;
    if (id == null) return Future.value(false);
    return _run(
        () => _repository.verifyRegistration(registrationId: id, otp: otp));
  }

  Future<bool> resend() {
    final id = _challenge?.id;
    if (id == null || resendSeconds > 0) return Future.value(false);
    return _run(() async {
      _accept(await _repository.resendRegistrationOtp(id));
    });
  }

  void _accept(RegistrationChallenge challenge) {
    if (_disposed) return;
    _challenge = challenge;
    _receivedAt = _now();
    _retryAt = null;
  }

  Future<bool> _run(Future<void> Function() operation,
      {String? timeoutMessage}) async {
    if (_busy || _disposed) return false;
    final version = _version;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await operation();
      return !_disposed && version == _version;
    } catch (error) {
      if (!_disposed && version == _version) {
        _error = error is ApiException
            ? (error.code == 'NETWORK_TIMEOUT'
                ? timeoutMessage ?? error.message
                : error.message)
            : 'Chưa thể hoàn tất yêu cầu. Vui lòng thử lại.';
        if (error is ApiException && error.retryAfterSeconds != null) {
          _retryAt = _now().add(Duration(seconds: error.retryAfterSeconds!));
        }
      }
      return false;
    } finally {
      if (!_disposed && version == _version) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _version++;
    _challenge = null;
    super.dispose();
  }
}
