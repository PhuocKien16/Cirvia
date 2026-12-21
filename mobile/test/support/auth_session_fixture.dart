import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/session/secure_session_storage.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';

// Fixtures are test-only. Runtime screens use the existing authenticated API.
class AuthTestServer {
  final users = <int, Map<String, dynamic>>{
    1: {
      'id': 1,
      'email': 'a@cirvia.test',
      'displayName': 'Người dùng A',
      'role': 'USER',
      'status': 'ACTIVE',
      'createdAt': '2026-02-03T10:00:00Z'
    },
    2: {
      'id': 2,
      'email': 'b@cirvia.test',
      'displayName': 'Người dùng B',
      'role': 'USER',
      'status': 'ACTIVE',
      'createdAt': '2026-05-06T10:00:00Z'
    },
  };
  final tokens = <String, int>{};
  final revoked = <String>{};
  final requests = <http.Request>[];
  Future<http.Response?> Function(http.Request)? intercept;
  int _sequence = 0;

  Future<http.Response> send(http.Request request) async {
    requests.add(request);
    final intercepted = await intercept?.call(request);
    return intercepted ?? response(request);
  }

  http.Response response(http.Request request) {
    final path = request.url.path;
    final token = request.headers['Authorization']?.replaceFirst('Bearer ', '');
    if (path.endsWith('/auth/login')) {
      final credentials = jsonDecode(request.body) as Map;
      final user = users.values
          .where((u) => u['email'] == credentials['email'])
          .firstOrNull;
      if (user == null) {
        return http.Response('{"message":"Sai thông tin đăng nhập"}', 401,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      final id = user['id'] as int;
      final issued = 'fixture-session-$id-${++_sequence}';
      tokens[issued] = id;
      return http.Response(jsonEncode({'token': issued, 'user': user}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (path.endsWith('/auth/logout')) {
      if (token != null) revoked.add(token);
      return http.Response('', 204);
    }
    if (path.endsWith('/auth/me')) {
      final id = tokens[token];
      if (id == null || revoked.contains(token)) return http.Response('', 403);
      return http.Response(jsonEncode(users[id]), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    return http.Response('[]', 200);
  }

  int calls(String suffix) =>
      requests.where((r) => r.url.path.endsWith(suffix)).length;
}

class AuthTestHarness {
  final AuthTestServer server;
  final SecureSessionStorage storage;
  late final SessionManager sessions;
  late final ApiClient api;
  late final AuthController auth;
  int clears = 0;

  AuthTestHarness(
      {AuthTestServer? server,
      SecureSessionStorage? storage,
      Duration timeout = const Duration(seconds: 15),
      void Function()? clearData})
      : server = server ?? AuthTestServer(),
        storage = storage ?? InMemorySessionStorage() {
    sessions = SessionManager(storage: this.storage);
    api = ApiClient(client: MockClient(this.server.send), timeout: timeout);
    auth = AuthController(
        authRepository: AuthApiRepository(api),
        sessionManager: sessions,
        apiClient: api,
        onSessionCleared: () {
          clears++;
          clearData?.call();
        });
  }

  Future<bool> loginA() => auth.login('a@cirvia.test', 'test-fixture-password');
  Future<bool> loginB() => auth.login('b@cirvia.test', 'test-fixture-password');
  void dispose() => auth.dispose();
}
