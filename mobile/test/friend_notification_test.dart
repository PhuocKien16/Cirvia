import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/incoming_request_screen.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/friend_requests_screen.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/screens/friends_screen.dart';
import 'package:cirvia_mobile/features/notices/data/repositories/friend_notification_api_repository.dart';
import 'package:cirvia_mobile/features/notices/domain/models/friend_notification_model.dart';
import 'package:cirvia_mobile/features/notices/domain/repositories/friend_notification_repository.dart';
import 'package:cirvia_mobile/features/notices/presentation/controllers/friend_notification_controller.dart';
import 'package:cirvia_mobile/features/notices/presentation/screens/notifications_screen.dart';
import 'package:cirvia_mobile/features/notices/presentation/widgets/notification_bell.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'friend_request_test.dart' show RequestsFixture, request;
import 'friends_management_test.dart' show FriendsFixture, friendsPage;

// Fixtures are confined to tests. Runtime DI uses persisted REST data exclusively.
FriendNotificationModel notification(int id, {bool actionable = true}) =>
    FriendNotificationModel(
        id: id,
        requestId: 10,
        requestVersion: 4,
        type: FriendNotificationType.request,
        actor: const UserSearchModel(id: 2, displayName: 'Người gửi'),
        actionable: actionable,
        createdAt: DateTime.utc(2026, 11, 12));
PaginatedResult<FriendNotificationModel> notifications(List<int> ids,
        {int page = 0, int pages = 1}) =>
    PaginatedResult(
        items: ids.map((id) => notification(id)).toList(),
        totalElements: 2,
        totalPages: pages,
        currentPage: page);

class NotificationFixture implements FriendNotificationRepository {
  int reads = 0;
  final pages = <int>[];
  Future<int> Function() count = () async => 1;
  Future<void> Function(int) read = (_) async {};
  Future<PaginatedResult<FriendNotificationModel>> Function(int) list =
      (_) async => notifications([7]);
  @override
  Future<PaginatedResult<FriendNotificationModel>> getNotifications(
      {int page = 0, int size = 20}) {
    pages.add(page);
    return list(page);
  }

  @override
  Future<void> markRead(int id) {
    reads++;
    return read(id);
  }

  @override
  Future<int> unreadCount() => count();
}

void main() {
  test('ending an account session does not start anonymous notification reads',
      () async {
    final requests = FriendRequestController(RequestsFixture());
    var countCalls = 0;
    final repo = NotificationFixture()
      ..count = () async {
        countCalls++;
        return 1;
      };
    final controller = FriendNotificationController(repo, requests);
    await controller.refresh();
    await controller.loadCount();
    final callsBefore = countCalls;
    controller.clear();
    requests.clear();
    await Future<void>.delayed(Duration.zero);
    expect(countCalls, callsBefore);
    expect(controller.items, isEmpty);
    expect(controller.unreadCount, isNull);
    controller.dispose();
    requests.dispose();
  });

  FriendNotificationController make(
      NotificationFixture repo, FriendRequestController requests) {
    final c = FriendNotificationController(repo, requests);
    addTearDown(() {
      c.dispose();
      requests.dispose();
    });
    return c;
  }

  test(
      'read waits for server, blocks duplicate taps and refreshes persisted count',
      () async {
    final gate = Completer<void>();
    final repo = NotificationFixture()..read = (_) => gate.future;
    final c = make(repo, FriendRequestController(RequestsFixture()));
    await c.loadCount();
    final reading = c.markRead(7);
    expect(c.isReading(7), isTrue);
    expect(c.unreadCount, 1);
    expect(await c.markRead(7), isFalse);
    expect(repo.reads, 1);
    repo.count = () async => 0;
    gate.complete();
    expect(await reading, isTrue);
    expect(c.unreadCount, 0);
    expect(c.isReading(7), isFalse);
  });

  test('read and network failures retain confirmed data and allow retry',
      () async {
    final repo = NotificationFixture();
    final c = make(repo, FriendRequestController(RequestsFixture()));
    await c.refresh();
    await c.loadCount();
    repo.read =
        (_) async => throw ApiException('Không được phép', statusCode: 403);
    expect(await c.markRead(7), isFalse);
    expect(c.unreadCount, 1);
    expect(c.actionError, 'Không được phép');
    repo.list =
        (_) async => throw ApiException('offline', code: 'NETWORK_UNAVAILABLE');
    await c.refresh();
    expect(c.items.single.id, 7);
    expect(c.error, contains('kiểm tra mạng'));
    repo.list = (_) async => notifications([]);
    await c.refresh();
    expect(c.error, isNull);
    expect(c.items, isEmpty);
  });

  test(
      'older count and inbox responses cannot overwrite refresh or a cleared session',
      () async {
    final count = Completer<int>();
    final list = Completer<PaginatedResult<FriendNotificationModel>>();
    final repo = NotificationFixture()..count = () => count.future;
    final c = make(repo, FriendRequestController(RequestsFixture()));
    final old = c.loadCount();
    repo.count = () async => 0;
    final fresh = c.loadCount(force: true);
    count.complete(5);
    await Future.wait([old, fresh]);
    expect(c.unreadCount, 0);
    repo.list = (_) => list.future;
    final pending = c.refresh();
    c.clear();
    list.complete(notifications([7]));
    await pending;
    expect(c.items, isEmpty);
    expect(c.unreadCount, isNull);
    expect(c.loading, isFalse);
  });

  test('pagination deduplicates and retries failed next page', () async {
    final repo = NotificationFixture()
      ..list =
          (p) async => notifications(p == 0 ? [7] : [7, 8], page: p, pages: 2);
    final c = make(repo, FriendRequestController(RequestsFixture()));
    await c.refresh();
    repo.list = (_) async => throw ApiException('Không thể tải');
    await c.loadMore();
    expect(c.moreError, isNotNull);
    expect(c.items.length, 1);
    repo.list = (p) async => notifications([7, 8], page: p, pages: 2);
    await c.loadMore();
    expect(c.items.map((n) => n.id), [7, 8]);
    expect(repo.pages, [0, 1, 1]);
    expect(c.hasMore, isFalse);
  });

  test('specific request verifies generation and ignores results after logout',
      () async {
    final repo = RequestsFixture();
    final c = FriendRequestController(repo);
    addTearDown(c.dispose);
    await c.loadIncomingRequest(10, 3);
    expect(c.detail, isNull);
    expect(c.detailError, contains('thay đổi'));
    await c.loadIncomingRequest(10, 4);
    expect(c.detail!.id, 10);
    final gate = Completer<FriendRequestModel>();
    repo.detail = (_) => gate.future;
    final loading = c.loadIncomingRequest(10, 4);
    c.clear();
    gate.complete(request(10));
    await loading;
    expect(c.detail, isNull);
    expect(c.detailLoading, isFalse);
  });

  test(
      'API maps actual contract fields, JWT, pagination, count and idempotent read',
      () async {
    final calls = <http.Request>[];
    final api = ApiClient(client: MockClient((r) async {
      calls.add(r);
      if (r.url.path.endsWith('/unread-count')) {
        return http.Response('{"unreadCount":3}', 200);
      }
      if (r.url.path.endsWith('/read')) return http.Response('', 204);
      return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 7,
                'requestId': 10,
                'requestVersion': 4,
                'type': 'FRIEND_REQUEST',
                'actor': {
                  'id': 2,
                  'displayName': 'Người gửi',
                  'bio': null,
                  'avatarId': null
                },
                'actionable': true,
                'createdAt': '2026-11-12T00:00:00Z',
                'readAt': null,
              }
            ],
            'totalElements': 1,
            'totalPages': 1,
            'number': 0
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }))
      ..setAuthToken('test-jwt');
    final repo = FriendNotificationApiRepository(api);
    final page = await repo.getNotifications(page: 2, size: 1);
    expect(page.items.single.actor.displayName, 'Người gửi');
    expect(page.items.single.requestVersion, 4);
    expect(page.items.single.readAt, isNull);
    expect(calls.single.url.queryParameters, {'page': '2', 'size': '1'});
    expect(await repo.unreadCount(), 3);
    await repo.markRead(7);
    expect(calls.last.method, 'POST');
    expect(calls.last.url.path, endsWith('/friends/notifications/7/read'));
    expect(calls.every((r) => r.headers['Authorization'] == 'Bearer test-jwt'),
        isTrue);
  });

  test('malformed notification responses fail in Vietnamese', () async {
    final api = ApiClient(
        client: MockClient((_) async =>
            http.Response('{"content":null,"unreadCount":-1}', 200)));
    final repo = FriendNotificationApiRepository(api);
    await expectLater(
        repo.getNotifications(),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', contains('không hợp lệ'))));
    await expectLater(repo.unreadCount(), throwsA(isA<ApiException>()));
  });

  testWidgets(
      'bell opens notification then D3 requests; accept updates friends and prevents stale actions',
      (tester) async {
    final requestsRepo = RequestsFixture();
    var accepted = false;
    requestsRepo.respondTo = (_, __, ___) async {
      accepted = true;
      return const RelationshipModel(
          userId: 2, state: RelationshipState.friends, version: 5);
    };
    requestsRepo.list = (incoming, number) async => PaginatedResult(
        items: incoming && !accepted ? [request(10)] : <FriendRequestModel>[],
        totalElements: incoming && !accepted ? 1 : 0,
        totalPages: incoming && !accepted ? 1 : 0,
        currentPage: 0);
    final requests = FriendRequestController(requestsRepo);
    final repo = NotificationFixture()..count = () async => accepted ? 0 : 1;
    final c = make(repo, requests);
    final friendsRepo = FriendsFixture()
      ..fetch = (_, __, ___) async => friendsPage(accepted ? [2] : []);
    final friends = FriendsController(friendsRepo, requests);
    addTearDown(friends.dispose);
    await friends.refresh();
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            appBar: AppBar(actions: [NotificationBell(controller: c)])),
        routes: {
          '/notifications': (_) => NotificationsScreen(controller: c),
          '/friends': (_) => FriendsScreen(controller: friends),
        },
        onGenerateRoute: (settings) {
          if (settings.name != '/friend-requests') return null;
          expect(settings.arguments, isNull);
          return MaterialPageRoute(
              builder: (_) => FriendRequestsScreen(controller: requests));
        }));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byType(NotificationBell));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã gửi cho bạn một lời mời kết bạn.'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendRequestsScreen), findsOneWidget);
    expect(repo.reads, 1);
    await tester.tap(find.text('Chấp nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Chấp nhận'), findsNothing);
    expect(requestsRepo.actions.single, (10, 4, FriendRequestAction.accept));
    expect(friends.totalFriends, 1);
    expect(c.unreadCount, 0);
    Navigator.of(tester.element(find.byType(FriendRequestsScreen)))
        .pushNamed('/friends');
    await tester.pumpAndSettle();
    expect(find.text('Bạn 2'), findsOneWidget);
    await tester.pumpWidget(
        const SizedBox()); // Dispose periodic timers before leaving the test.
  });

  testWidgets(
      'processed notification and empty/error states show Vietnamese recovery',
      (tester) async {
    final repo = NotificationFixture()
      ..list = (_) async => PaginatedResult(
          items: [notification(7, actionable: false)],
          totalElements: 1,
          totalPages: 1,
          currentPage: 0);
    final requestsRepo = RequestsFixture()
      ..detail = (_) async =>
          throw ApiException('Lời mời đã được xử lý.', statusCode: 409);
    final requests = FriendRequestController(requestsRepo);
    final c = make(repo, requests);
    await tester.pumpWidget(MaterialApp(
        home: NotificationsScreen(controller: c),
        onGenerateRoute: (s) => MaterialPageRoute(
            builder: (_) => IncomingRequestScreen(
                controller: requests, requestId: 10, requestVersion: 4))));
    await tester.pumpAndSettle();
    expect(find.textContaining('đã được xử lý hoặc thu hồi'), findsOneWidget);
    await tester.tap(find.textContaining('đã được xử lý hoặc thu hồi'));
    await tester.pumpAndSettle();
    expect(find.text('Lời mời đã được xử lý.'), findsOneWidget);
    expect(find.text('Chấp nhận'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    repo.list = (_) async => throw ApiException('Không thể kết nối.');
    await c.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsOneWidget);
    repo.list = (_) async => notifications([]);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa có thông báo nào'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
