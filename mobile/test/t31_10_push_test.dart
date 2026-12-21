import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/push/domain/push_models.dart';
import 'package:cirvia_mobile/features/push/presentation/push_controller.dart';
import 'package:cirvia_mobile/features/push/data/firebase_push_platform.dart';
import 'package:cirvia_mobile/features/posts/domain/repositories/post_repository.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';

class PlatformMock implements PushPlatform {
  final messages = StreamController<PushEnvelope>.broadcast(),
      opened = StreamController<PushEnvelope>.broadcast(),
      tokens = StreamController<String>.broadcast();
  bool configured = true;
  PushPermission allowed = PushPermission.granted;
  int gets = 0, deletes = 0, requests = 0;
  @override
  Stream<PushEnvelope> get foreground => messages.stream;
  @override
  Stream<PushEnvelope> get taps => opened.stream;
  @override
  Stream<String> get tokenChanges => tokens.stream;
  @override
  Future<bool> initialize() async => configured;
  @override
  Future<PushPermission> permission({bool request = false}) async {
    if (request) requests++;
    return allowed;
  }

  @override
  Future<String?> token() async {
    gets++;
    return 'MOCKED-not-a-real-FCM-token';
  }

  @override
  Future<void> deleteToken() async {
    deletes++;
  }

  Future<void> close() async {
    await messages.close();
    await opened.close();
    await tokens.close();
  }
}

class Prefs implements PushPreferences {
  bool? on = true;
  @override
  Future<bool?> enabled() async => on;
  @override
  Future<void> setEnabled(bool value) async {
    on = value;
  }

  @override
  Future<String> installation() async => '00000000-0000-4000-8000-000000000001';
}

class Api implements PushRepository {
  int registered = 0, revoked = 0, resolved = 0;
  bool fail = false;
  bool serverConfigured = true;
  @override
  Future<bool> deliveryConfigured() async => serverConfigured;
  PushRoute route = const PushRoute('CHAT', 77);
  @override
  Future<void> register(String installation, String token) async {
    registered++;
    if (fail) throw Exception('Mock transport outage');
  }

  @override
  Future<void> revoke(String installation) async {
    revoked++;
  }

  @override
  Future<PushRoute> resolve(int id) async {
    resolved++;
    if (fail) throw Exception('Unavailable');
    return route;
  }
}

class Posts implements PostRepository {
  bool unavailable = false;
  @override
  Future<PostModel> getPostById(int id) async {
    if (unavailable) throw Exception('Hidden');
    return PostModel(
        id: id,
        authorId: 1,
        authorDisplayName: 'Fixture',
        authorEmail: '',
        text: '',
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
      'registered device reports missing backend sender without claiming delivery',
      () async {
    final p = PlatformMock(), a = Api()..serverConfigured = false;
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.bindSession(1, 1);
    await c.initialize();
    await pumpEventQueue();
    expect(a.registered, 1);
    expect(c.status, contains('máy chủ chưa cấu hình'));
    c.dispose();
    await p.close();
  });
  test('normal configured Android builds enable Firebase without a hidden flag',
      () {
    expect(FirebasePushPlatform.enabled, true);
  });
  test(
      'first authenticated session offers opt-in once, then registers after permission',
      () async {
    final p = PlatformMock(), a = Api(), prefs = Prefs()..on = null;
    var offers = 0;
    final c = PushController(
        platform: p,
        preferences: prefs,
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.askPermission = () async {
      offers++;
      return true;
    };
    await c.initialize();
    await pumpEventQueue();
    expect(offers, 0);
    c.bindSession(1, 1);
    await pumpEventQueue();
    expect(offers, 1);
    expect(p.requests, 1);
    expect(a.registered, 1);
    c.synchronize();
    await pumpEventQueue();
    expect(offers, 1);
    expect(prefs.on, true);
    c.dispose();
    await p.close();
  });
  test(
      'declined offer and explicit opt-out survive resume without requesting Android permission',
      () async {
    for (final previous in <bool?>[null, false]) {
      final p = PlatformMock(), a = Api(), prefs = Prefs()..on = previous;
      var offers = 0;
      final c = PushController(
          platform: p,
          preferences: prefs,
          repository: a,
          posts: Posts(),
          refreshInApp: () async {});
      c.askPermission = () async {
        offers++;
        return false;
      };
      c.bindSession(1, 1);
      await c.initialize();
      await pumpEventQueue();
      c.synchronize();
      await pumpEventQueue();
      expect(offers, previous == null ? 1 : 0);
      expect(p.requests, 0);
      expect(a.registered, 0);
      expect(prefs.on, false);
      c.dispose();
      await p.close();
    }
  });
  for (final scenario in <(String, PushRoute, String)>[
    ('FRIEND', const PushRoute('NOTIFICATIONS', 12), '/friend-requests'),
    ('POST_REACTION', const PushRoute('POST', 42), '/post-detail'),
    ('CHAT', const PushRoute('CHAT', 77), '/chat-conversation'),
    ('CONTENT', const PushRoute('DECISION', 23), '/content-decision'),
  ]) {
    test('${scenario.$1} tap uses authorized backend target', () async {
      final p = PlatformMock(), a = Api()..route = scenario.$2;
      final opened = <PushNavigation>[];
      final c = PushController(
          platform: p,
          preferences: Prefs(),
          repository: a,
          posts: Posts(),
          refreshInApp: () async {});
      c.navigate = (destination) async {
        opened.add(destination);
      };
      c.bindSession(1, 1);
      await c.initialize();
      p.opened.add(PushEnvelope(101, 1, scenario.$1));
      await pumpEventQueue();
      expect(opened.single.route, scenario.$3);
      expect(a.resolved, 1);
      c.dispose();
      await p.close();
    });
  }
  test('metadata parser rejects malformed versions, IDs and arbitrary routes',
      () {
    expect(
        PushEnvelope.parse(
            {'v': '2', 'eventId': '1', 'recipientId': '1', 'kind': 'CHAT'}),
        isNull);
    expect(
        PushEnvelope.parse(
            {'v': '1', 'eventId': '-1', 'recipientId': '1', 'kind': 'CHAT'}),
        isNull);
    expect(
        PushEnvelope.parse({
          'v': '1',
          'eventId': '1',
          'recipientId': '1',
          'kind': 'https://bad.invalid'
        }),
        isNull);
    expect(
        PushEnvelope.parse(
                {'v': '1', 'eventId': '1', 'recipientId': '1', 'kind': 'CHAT'})!
            .eventId,
        1);
  });
  test('unconfigured Firebase is safe and never obtains or registers a token',
      () async {
    final p = PlatformMock()..configured = false, a = Api();
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.bindSession(1, 1);
    await c.initialize();
    await pumpEventQueue();
    expect(c.configured, false);
    expect(p.gets, 0);
    expect(a.registered, 0);
    await c.setEnabled(true);
    expect(c.status, contains('cấu hình'));
    c.dispose();
    await p.close();
  });
  test(
      'permission denied never registers, opt-out revokes and deletes local token',
      () async {
    final p = PlatformMock()..allowed = PushPermission.denied, a = Api();
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.bindSession(1, 1);
    await c.initialize();
    await pumpEventQueue();
    expect(p.gets, 0);
    expect(a.registered, 0);
    expect(a.revoked, greaterThan(0));
    p.allowed = PushPermission.granted;
    await c.setEnabled(true);
    expect(a.registered, 1);
    await c.setEnabled(false);
    expect(c.optedIn, false);
    expect(p.deletes, 1);
    c.dispose();
    await p.close();
  });
  test(
      'foreground deduplicates hints and refreshes server counts without navigating',
      () async {
    final p = PlatformMock(), a = Api();
    int refreshes = 0, navigations = 0;
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {
          refreshes++;
        });
    c.navigate = (_) async {
      navigations++;
    };
    c.bindSession(1, 1);
    await c.initialize();
    p.messages.add(const PushEnvelope(4, 1, 'CHAT'));
    p.messages.add(const PushEnvelope(4, 1, 'CHAT'));
    p.messages.add(const PushEnvelope(5, 2, 'CHAT'));
    await pumpEventQueue();
    expect(refreshes, 1);
    expect(navigations, 0);
    c.dispose();
    await p.close();
  });
  test('cold tap waits for matching login and resolves destination on Backend',
      () async {
    final p = PlatformMock(), a = Api();
    final opened = <PushNavigation>[];
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.navigate = (r) async {
      opened.add(r);
    };
    await c.initialize();
    p.opened.add(const PushEnvelope(8, 1, 'CHAT'));
    await pumpEventQueue();
    expect(a.resolved, 0);
    c.bindSession(1, 1);
    await pumpEventQueue();
    expect(opened.single.route, '/chat-conversation');
    expect(opened.single.arguments, 77);
    p.opened.add(const PushEnvelope(8, 1, 'CHAT'));
    await pumpEventQueue();
    expect(a.resolved, 1);
    c.dispose();
    await p.close();
  });
  test(
      'account switch drops old recipient tap and unlinks native token before registering',
      () async {
    final p = PlatformMock(), a = Api();
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.navigate = (_) async {
      fail('Old account must not navigate');
    };
    c.bindSession(1, 1);
    await c.initialize();
    await pumpEventQueue();
    c.bindSession(null, 2);
    c.bindSession(2, 3);
    p.opened.add(const PushEnvelope(9, 1, 'CONTENT'));
    await pumpEventQueue();
    expect(p.deletes, 1);
    expect(a.resolved, 0);
    expect(a.registered, 2);
    c.dispose();
    await p.close();
  });
  test(
      'hidden post or failed resolve shows recovery and never opens stale content',
      () async {
    final p = PlatformMock(),
        a = Api()..route = const PushRoute('POST', 4, commentId: 7);
    final posts = Posts()..unavailable = true;
    String? notice;
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: posts,
        refreshInApp: () async {});
    c.navigate = (_) async {
      fail('Unavailable post must not navigate');
    };
    c.showNotice = (n) => notice = n;
    c.bindSession(1, 1);
    await c.initialize();
    p.opened.add(const PushEnvelope(11, 1, 'COMMENT'));
    await pumpEventQueue();
    expect(notice, contains('không còn khả dụng'));
    c.dispose();
    await p.close();
  });
  test(
      'token refresh retries registration without affecting app state on network failure',
      () async {
    final p = PlatformMock(), a = Api();
    final c = PushController(
        platform: p,
        preferences: Prefs(),
        repository: a,
        posts: Posts(),
        refreshInApp: () async {});
    c.bindSession(1, 1);
    await c.initialize();
    await pumpEventQueue();
    a.fail = true;
    p.tokens.add('MOCKED-refresh');
    await pumpEventQueue();
    expect(a.registered, 2);
    expect(c.status, contains('Chưa thể đồng bộ'));
    expect(c.optedIn, true);
    c.dispose();
    await p.close();
  });
}
