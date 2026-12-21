import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/repositories/password_repository.dart';
import 'auth_controller.dart';

class ChangePasswordController extends ChangeNotifier {
  final PasswordRepository _repository;
  final AuthController _auth;
  final int? _ownerId;
  ChangePasswordController(this._repository, this._auth)
      : _ownerId = _auth.currentUser?.id;
  bool _busy = false, _disposed = false, _completed = false;
  String? _error;
  bool get isBusy => _busy;
  bool get completed => _completed;
  String? get error => _error;
  bool get _ownsSession =>
      _ownerId != null &&
      _auth.isAuthenticated &&
      _auth.currentUser?.id == _ownerId;
  bool get canSubmit => !_disposed && !_busy && !_completed && _ownsSession;

  Future<bool> change(String currentPassword, String newPassword) async {
    if (!canSubmit) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.changePassword(
          currentPassword: currentPassword, newPassword: newPassword);
      if (!_ownsSession) return false;
      await _auth.completePasswordUpdate(expectedUserId: _ownerId);
      if (!_disposed) _completed = true;
      return true;
    } catch (error) {
      if (!_disposed && _ownsSession) {
        _error = error is ApiException
            ? error.message
            : 'Chưa thể đổi mật khẩu. Vui lòng thử lại.';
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
    super.dispose();
  }
}
