import 'secure_session_storage.dart';

class SessionManager {
  static const String _keyToken = 'cirvia_secure_auth_token';
  static const String _keyUserId = 'cirvia_secure_user_id';
  static const String _keyUserRole = 'cirvia_secure_user_role';
  final SecureSessionStorage _storage;
  Future<void> _writes = Future.value();
  bool _signedOut = false;

  SessionManager({SecureSessionStorage? storage})
      : _storage = storage ?? FlutterSecureSessionStorage();

  Future<void> _serialize(Future<void> Function() operation) {
    final next = _writes.then((_) => operation());
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> saveSession(
          {required String token, required int userId, required String role}) =>
      _serialize(() async {
        try {
          await _storage.write(key: _keyUserId, value: userId.toString());
          await _storage.write(key: _keyUserRole, value: role);
          // The token is the commit marker; a partial write is not a session.
          await _storage.write(key: _keyToken, value: token);
          _signedOut = false;
        } catch (_) {
          await _eraseOwnedKeys();
          rethrow;
        }
      });

  Future<String?> getToken() async {
    await _writes;
    return _signedOut ? null : _storage.read(key: _keyToken);
  }

  Future<int?> getUserId() async {
    await _writes;
    if (_signedOut) return null;
    final value = await _storage.read(key: _keyUserId);
    return value == null ? null : int.tryParse(value);
  }

  Future<String?> getUserRole() async {
    await _writes;
    return _signedOut ? null : _storage.read(key: _keyUserRole);
  }

  Future<void> clearSession() {
    _signedOut = true;
    return _serialize(_eraseOwnedKeys);
  }

  Future<void> _eraseOwnedKeys() async {
    await Future.wait([_keyToken, _keyUserId, _keyUserRole].map((key) async {
      try {
        await _storage.delete(key: key);
      } catch (_) {
        // Never silently retain a usable secret after a platform delete error.
        // Surface overwrite failures and keep the app signed out.
        await _storage.write(key: key, value: '');
      }
    }));
  }
}
