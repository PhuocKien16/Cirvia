import 'package:flutter/foundation.dart';
import '../../../../core/network/api_client.dart' show ApiClient;
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_manager.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthController extends ChangeNotifier {
  final AuthRepository _authRepository;
  final SessionManager _sessionManager;
  final ApiClient? _apiClient;
  final VoidCallback? onSessionCleared;

  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isRestoring = true;
  String? _errorMessage;

  AuthController({
    required AuthRepository authRepository,
    required SessionManager sessionManager,
    ApiClient? apiClient,
    this.onSessionCleared,
  })  : _authRepository = authRepository,
        _sessionManager = sessionManager,
        _apiClient = apiClient;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isRestoring => _isRestoring;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;

  Future<bool> restoreSession() async {
    _isRestoring = true;
    notifyListeners();

    try {
      final token = await _sessionManager.getToken();
      if (token == null || token.isEmpty) {
        _isRestoring = false;
        notifyListeners();
        return false;
      }

      final apiClient = _apiClient;
      if (apiClient != null) {
        apiClient.setAuthToken(token);
      }

      final user = await _authRepository.getCurrentUser();
      if (user.status != UserStatus.active) {
        await logout();
        _isRestoring = false;
        notifyListeners();
        return false;
      }

      _currentUser = user;
      _isRestoring = false;
      notifyListeners();
      return true;
    } catch (_) {
      // Session revoked, expired, or network unreachable
      await _sessionManager.clearSession();
      final apiClient = _apiClient;
      if (apiClient != null) {
        apiClient.setAuthToken(null);
      }
      _currentUser = null;
      _isRestoring = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final session = await _authRepository.login(
        email: email,
        password: password,
      );
      _currentUser = session.user;
      await _sessionManager.saveSession(
        token: session.token,
        userId: session.user.id,
        role: session.user.role.name,
      );
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage =
          e is ApiException ? e.message : 'Đăng nhập không thành công';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _authRepository.register(
        email: email,
        password: password,
        displayName: displayName,
      );
      return await login(email, password);
    } catch (e) {
      _errorMessage =
          e is ApiException ? e.message : 'Đăng ký không thành công';
      _setLoading(false);
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _authRepository.logout();
    } finally {
      _currentUser = null;
      await _sessionManager.clearSession();
      final apiClient = _apiClient;
      if (apiClient != null) {
        apiClient.setAuthToken(null);
      }
      onSessionCleared?.call();
      notifyListeners();
    }
  }

  Future<HealthModel> checkHealth() async {
    return await _authRepository.checkHealth();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
