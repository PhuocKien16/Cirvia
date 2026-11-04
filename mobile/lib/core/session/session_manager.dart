import 'secure_session_storage.dart';

class SessionManager {
  static const String _keyToken = 'cirvia_secure_auth_token';
  static const String _keyUserId = 'cirvia_secure_user_id';
  static const String _keyUserRole = 'cirvia_secure_user_role';

  final SecureSessionStorage _storage;

  SessionManager({SecureSessionStorage? storage})
      : _storage = storage ?? FlutterSecureSessionStorage();

  Future<void> saveSession(
      {required String token,
      required int userId,
      required String role}) async {
    await _storage.write(key: _keyToken, value: token);
    await _storage.write(key: _keyUserId, value: userId.toString());
    await _storage.write(key: _keyUserRole, value: role);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _keyToken);
  }

  Future<int?> getUserId() async {
    final str = await _storage.read(key: _keyUserId);
    return str != null ? int.tryParse(str) : null;
  }

  Future<String?> getUserRole() async {
    return await _storage.read(key: _keyUserRole);
  }

  Future<void> clearSession() async {
    await _storage.deleteAll();
  }
}
