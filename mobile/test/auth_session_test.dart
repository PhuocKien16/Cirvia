import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/network/api_exception.dart' as canonical;
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/core/session/secure_session_storage.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'support/auth_session_fixture.dart';

const tokenKey = 'cirvia_secure_auth_token';

class DeleteFailsStorage extends InMemorySessionStorage {
  @override
  Future<void> delete({required String key}) async =>
      throw StateError('delete failed');
}

class LockedStorage extends InMemorySessionStorage {
  bool locked = false;
  @override
  Future<void> delete({required String key}) async {
    if (locked) throw StateError('storage unavailable');
    await super.delete(key: key);
  }

  @override
  Future<void> write({required String key, required String value}) async {
    if (locked) throw StateError('storage unavailable');
    await super.write(key: key, value: value);
  }
}

void main() {
  test('network errors and auth errors use the same ApiException type', () {
    expect(ApiException('test'), isA<canonical.ApiException>());
  });

  test(
      'logout erases owned keys before server reply; duplicate taps use one request',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    expect(await h.loginA(), isTrue);
    final bearer = await h.sessions.getToken();
    await h.storage.write(key: 'unrelated-setting', value: 'keep');
    final reply = Completer<http.Response>();
    h.server.intercept = (request) async =>
        request.url.path.endsWith('/auth/logout') ? reply.future : null;
    final before = h.clears;
    final first = h.auth.logout();
    expect(h.auth.isClearingSession, isTrue);
    final duplicate = h.auth.logout();
    expect(identical(first, duplicate), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(h.auth.currentUser, isNull);
    expect(h.auth.isLoggingOut, isTrue);
    expect(h.auth.isClearingSession, isFalse);
    expect(await h.loginB(), isFalse);
    expect(await h.sessions.getToken(), isNull);
    expect(await h.sessions.getUserId(), isNull);
    expect(await h.sessions.getUserRole(), isNull);
    expect(await h.storage.read(key: 'unrelated-setting'), 'keep');
    expect(h.clears, before + 1);
    expect(h.server.calls('/auth/logout'), 1);
    expect(h.server.requests.last.headers['Authorization'], 'Bearer $bearer');
    reply.complete(http.Response('', 204));
    await Future.wait([first, duplicate]);
    expect(h.auth.isLoggingOut, isFalse);
    expect(h.auth.sessionCleanupFailed, isFalse);
  });

  test('offline logout remains logged out after a new controller is created',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    h.server.intercept = (r) async {
      if (r.url.path.endsWith('/auth/logout')) {
        throw const SocketException('offline');
      }
      return null;
    };
    await h.auth.logout();
    expect(h.auth.sessionNotice, contains('Chưa thể xác nhận'));
    expect(await h.storage.read(key: tokenKey), isNull);
    final fresh = AuthController(
        authRepository: AuthApiRepository(h.api),
        sessionManager: SessionManager(storage: h.storage),
        apiClient: h.api);
    addTearDown(fresh.dispose);
    final reads = h.server.calls('/auth/me');
    expect(await fresh.restoreSession(), isFalse);
    expect(fresh.isAuthenticated, isFalse);
    expect(h.server.calls('/auth/me'), reads);
  });

  test(
      'offline restore keeps the credential and retry verifies the same account',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final saved = await h.sessions.getToken();
    final fresh = AuthController(
        authRepository: AuthApiRepository(h.api),
        sessionManager: SessionManager(storage: h.storage),
        apiClient: h.api);
    addTearDown(fresh.dispose);
    h.server.intercept = (_) async => throw const SocketException('offline');
    expect(await fresh.restoreSession(), isFalse);
    expect(fresh.isAuthenticated, isFalse);
    expect(fresh.restoreError, isNotNull);
    expect(await h.storage.read(key: tokenKey), saved);
    h.server.intercept = null;
    expect(await fresh.restoreSession(), isTrue);
    expect(fresh.currentUser?.id, 1);
    expect(fresh.restoreError, isNull);
  });

  test(
      'restore never accepts a revoked credential or retains its private identity',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    h.server.revoked.add((await h.sessions.getToken())!);
    final fresh = AuthController(
        authRepository: AuthApiRepository(h.api),
        sessionManager: SessionManager(storage: h.storage),
        apiClient: h.api);
    addTearDown(fresh.dispose);
    expect(await fresh.restoreSession(), isFalse);
    expect(await h.storage.read(key: tokenKey), isNull);
    expect(fresh.currentUser, isNull);
    expect(fresh.sessionNotice, contains('hết hạn'));
  });

  test('simultaneous 401 replies end one session and clear caches once',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final replies = [Completer<http.Response>(), Completer<http.Response>()];
    var sent = 0;
    h.server.intercept = (r) async =>
        r.url.path.contains('/protected/') ? replies[sent++].future : null;
    final before = h.clears;
    final one =
        expectLater(h.api.get('/protected/one'), throwsA(isA<ApiException>()));
    final two =
        expectLater(h.api.get('/protected/two'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    for (final reply in replies) {
      reply.complete(http.Response('', 401));
    }
    await Future.wait([one, two]);
    expect(h.auth.isAuthenticated, isFalse);
    expect(h.clears, before + 1);
    expect(h.server.calls('/auth/logout'), 0);
  });

  for (final method in ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'MULTIPART']) {
    test('$method uses the shared authenticated 401 policy', () async {
      final h = AuthTestHarness();
      addTearDown(h.dispose);
      await h.loginA();
      h.server.intercept = (r) async =>
          r.url.path.endsWith('/guarded') ? http.Response('', 401) : null;
      Future<dynamic> request;
      switch (method) {
        case 'POST':
          request = h.api.post('/guarded', body: {'text': 'test'});
        case 'PUT':
          request = h.api.put('/guarded', body: {'text': 'test'});
        case 'PATCH':
          request = h.api.patch('/guarded', body: {'text': 'test'});
        case 'DELETE':
          request = h.api.delete('/guarded');
        case 'MULTIPART':
          final file = File('build/task15-test-upload.txt');
          await file.writeAsString('test-only upload');
          addTearDown(() => file.delete());
          request = h.api.uploadMultipart('/guarded', file);
        default:
          request = h.api.get('/guarded');
      }
      await expectLater(request, throwsA(isA<ApiException>()));
      expect(h.auth.isAuthenticated, isFalse);
      expect(await h.sessions.getToken(), isNull);
    });
  }

  test('a resource 403 with a valid /auth/me check preserves the session',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    h.server.intercept = (r) async => r.url.path.endsWith('/blocked-resource')
        ? http.Response('', 403)
        : null;
    await expectLater(
        h.api.get('/blocked-resource'),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 403)));
    expect(h.auth.currentUser?.id, 1);
    expect(h.server.calls('/auth/me'), 1);
    expect(await h.sessions.getToken(), isNotNull);
  });

  test(
      'concurrent legacy 403 replies share one probe and invalidate only a confirmed bad session',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final probe = Completer<http.Response>();
    h.server.intercept = (r) async {
      if (r.url.path.endsWith('/auth/me')) return probe.future;
      return http.Response('', 403);
    };
    final before = h.clears;
    final first =
        expectLater(h.api.get('/private-one'), throwsA(isA<ApiException>()));
    final second =
        expectLater(h.api.get('/private-two'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(h.server.calls('/auth/me'), 1);
    probe.complete(http.Response('', 403));
    await Future.wait([first, second]);
    expect(h.clears, before + 1);
    expect(h.auth.isAuthenticated, isFalse);
  });

  test(
      'a failed legacy 403 probe cannot prove expiry while the server is offline',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    h.server.intercept = (r) async {
      if (r.url.path.endsWith('/auth/me')) {
        throw const SocketException('offline');
      }
      return http.Response('', 403);
    };
    await expectLater(h.api.get('/private'), throwsA(isA<ApiException>()));
    expect(h.auth.isAuthenticated, isTrue);
  });

  test('timeout and failed public login do not expire a valid bearer session',
      () async {
    final h = AuthTestHarness(timeout: const Duration(milliseconds: 10));
    addTearDown(h.dispose);
    await h.loginA();
    final pending = Completer<http.Response>();
    h.server.intercept =
        (r) async => r.url.path.endsWith('/slow') ? pending.future : null;
    await expectLater(
        h.api.get('/slow'),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'NETWORK_TIMEOUT')));
    expect(h.auth.isAuthenticated, isTrue);
    await expectLater(
        h.api.post('/auth/login', body: {'email': 'missing@cirvia.test'}),
        throwsA(isA<ApiException>()));
    expect(h.auth.isAuthenticated, isTrue);
    expect(h.server.requests.last.headers['Authorization'], isNull);
    pending.complete(http.Response('[]', 200));
  });

  test('a pending legacy 403 probe cannot return A error or expire B',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final probe = Completer<http.Response>();
    h.server.intercept = (r) async {
      if (r.url.path.endsWith('/auth/me')) return probe.future;
      if (r.url.path.endsWith('/denied')) return http.Response('', 403);
      return null;
    };
    final denied = expectLater(
        h.api.get('/denied'),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'SESSION_CHANGED')));
    await Future<void>.delayed(Duration.zero);
    await h.auth.logout();
    await h.loginB();
    final before = h.clears;
    probe.complete(http.Response('', 403));
    await denied;
    expect(h.auth.currentUser?.id, 2);
    expect(h.clears, before);
  });

  for (final status in [200, 401, 403]) {
    test('late A response ($status) cannot return private data or expire B',
        () async {
      final h = AuthTestHarness();
      addTearDown(h.dispose);
      await h.loginA();
      final late = Completer<http.Response>();
      h.server.intercept =
          (r) async => r.url.path.endsWith('/late') ? late.future : null;
      final old = expectLater(
          h.api.get('/late'),
          throwsA(isA<ApiException>()
              .having((e) => e.code, 'code', 'SESSION_CHANGED')));
      await h.auth.logout();
      await h.loginB();
      final before = h.clears;
      late.complete(http.Response('{"private":"A"}', status));
      await old;
      expect(h.auth.currentUser?.id, 2);
      expect(h.clears, before);
      expect(await h.sessions.getUserId(), 2);
    });
  }

  test(
      'private identity refresh is coalesced and refresh after logout cannot restore A',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final response = Completer<http.Response>();
    h.server.intercept =
        (r) async => r.url.path.endsWith('/auth/me') ? response.future : null;
    final one = expectLater(h.auth.refreshCurrentUser(), throwsA(anything));
    final two = expectLater(h.auth.refreshCurrentUser(), throwsA(anything));
    await h.auth.logout();
    response.complete(http.Response('{}', 200));
    await Future.wait([one, two]);
    expect(h.server.calls('/auth/me'), 1);
    expect(h.auth.currentUser, isNull);
  });

  test(
      'platform delete failure overwrites the secret; unrelated secure values survive',
      () async {
    final storage = DeleteFailsStorage();
    final h = AuthTestHarness(storage: storage);
    addTearDown(h.dispose);
    await h.loginA();
    await storage.write(key: 'unrelated', value: 'keep');
    await h.auth.logout();
    expect(await storage.read(key: tokenKey), '');
    expect(await storage.read(key: 'unrelated'), 'keep');
    expect(h.auth.sessionCleanupFailed, isFalse);
    expect(await SessionManager(storage: storage).getToken(), '');
  });

  test(
      'unerasable storage is observable and blocks a new account until cleanup retry succeeds',
      () async {
    final storage = LockedStorage();
    final h = AuthTestHarness(storage: storage);
    addTearDown(h.dispose);
    await h.loginA();
    storage.locked = true;
    await h.auth.logout();
    expect(h.auth.isAuthenticated, isFalse);
    expect(h.auth.sessionCleanupFailed, isTrue);
    expect(h.auth.sessionNotice, contains('Không thể xóa'));
    expect(await h.loginB(), isFalse);
    storage.locked = false;
    await h.auth.retrySessionCleanup();
    expect(await storage.read(key: tokenKey), isNull);
    expect(await h.loginB(), isTrue);
    expect(h.auth.currentUser?.id, 2);
  });
}
