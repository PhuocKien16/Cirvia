import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/incoming_request_screen.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/widgets/friend_request_card.dart';
import 'package:cirvia_mobile/features/notices/domain/models/friend_notification_model.dart';
import 'package:cirvia_mobile/features/notices/presentation/controllers/friend_notification_controller.dart';
import 'package:cirvia_mobile/features/notices/presentation/screens/notifications_screen.dart';
import 'package:cirvia_mobile/features/notices/presentation/widgets/friend_notification_card.dart';
import 'package:cirvia_mobile/features/notices/presentation/widgets/notification_bell.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/friend_requests_screen.dart';
import 'friend_notification_test.dart' show NotificationFixture;
import 'friend_request_test.dart' show RequestsFixture, request;

// Controlled fixtures only in tests; production repositories always read Spring Boot/MySQL.
FriendNotificationModel notice(
        {int id = 7,
        int requestId = 10,
        bool read = false,
        bool actionable = true,
        bool accepted = false,
        String name = 'Người gửi'}) =>
    FriendNotificationModel(
        id: id,
        requestId: requestId,
        requestVersion: 4,
        type: accepted
            ? FriendNotificationType.accepted
            : FriendNotificationType.request,
        actor: UserSearchModel(id: 2, displayName: name),
        actionable: actionable,
        createdAt: DateTime.utc(2026, 11, 13, 8),
        readAt: read ? DateTime.utc(2026, 11, 13, 9) : null);
PaginatedResult<FriendNotificationModel> inbox(
        List<FriendNotificationModel> values) =>
    PaginatedResult(
        items: values,
        totalElements: values.length,
        totalPages: values.isEmpty ? 0 : 1,
        currentPage: 0);

class CenterFixture extends NotificationFixture {
  int countCalls = 0, activeCounts = 0, peakCounts = 0;
  @override
  Future<int> unreadCount() async {
    countCalls++;
    activeCounts++;
    if (activeCounts > peakCounts) peakCounts = activeCounts;
    try {
      return await count();
    } finally {
      activeCounts--;
    }
  }
}

void main() {
  FriendNotificationController make(CenterFixture repo,
      [FriendRequestController? requests]) {
    final relations = requests ?? FriendRequestController(RequestsFixture());
    final c = FriendNotificationController(repo, relations);
    addTearDown(() {
      c.dispose();
      relations.dispose();
    });
    return c;
  }

  test('overlapping count requests share one real repository read', () async {
    final gate = Completer<int>();
    final repo = CenterFixture()..count = () => gate.future;
    final c = make(repo);
    final a = c.loadCount(), b = c.loadCount(), d = c.loadCount();
    expect(repo.countCalls, 1);
    expect(c.unreadCount, isNull);
    gate.complete(12);
    await Future.wait([a, b, d]);
    expect(c.unreadCount, 12);
    expect(repo.peakCounts, 1);
  });

  test(
      'mark-read invalidates an older count and queues exactly one fresh count',
      () async {
    final gate = Completer<int>();
    final repo = CenterFixture()..count = () => gate.future;
    final c = make(repo);
    final old = c.loadCount();
    repo.count = () async => 0;
    final read = c.markRead(7);
    await Future<void>.delayed(Duration.zero);
    expect(repo.countCalls, 1);
    expect(c.unreadCount, isNull);
    gate.complete(99);
    await old;
    expect(await read, isTrue);
    expect(c.unreadCount, 0);
    expect(repo.countCalls, 2);
    expect(repo.peakCounts, 1);
  });

  test(
      'count errors never manufacture zero and recovery clears the stale-count error',
      () async {
    final repo = CenterFixture()
      ..count = () async =>
          throw ApiException('offline', code: 'NETWORK_UNAVAILABLE');
    final c = make(repo);
    await c.loadCount();
    expect(c.unreadCount, isNull);
    expect(c.countError, isNotNull);
    repo.count = () async => 8;
    await c.loadCount();
    expect(c.unreadCount, 8);
    expect(c.countError, isNull);
    repo.count =
        () async => throw ApiException('offline', code: 'NETWORK_UNAVAILABLE');
    await c.loadCount();
    expect(c.unreadCount, 8);
    expect(c.countError, isNotNull);
    repo.count = () async => 0;
    await c.loadCount();
    expect(c.unreadCount, 0);
    expect(c.countError, isNull);
  });

  test(
      'clear allows new account count without joining or restoring the previous session',
      () async {
    final oldGate = Completer<int>();
    final repo = CenterFixture()..count = () => oldGate.future;
    final c = make(repo);
    final old = c.loadCount();
    c.clear();
    repo.count = () async => 3;
    await c.loadCount();
    expect(c.unreadCount, 3);
    oldGate.complete(80);
    await old;
    expect(c.unreadCount, 3);
    expect(c.countError, isNull);
  });

  test(
      'overlapping inbox refreshes coalesce, but a committed read replaces an old snapshot',
      () async {
    final oldGate = Completer<PaginatedResult<FriendNotificationModel>>();
    final repo = CenterFixture()..list = (_) => oldGate.future;
    final c = make(repo);
    final old = c.refresh(), same = c.refresh();
    expect(repo.pages, [0]);
    repo.list = (_) async => inbox([notice(read: true)]);
    expect(await c.markRead(7), isTrue);
    oldGate.complete(inbox([notice()]));
    await Future.wait([old, same]);
    expect(c.items.single.readAt, isNotNull);
    expect(repo.pages, [0, 0]);
  });

  testWidgets(
      'badge hides zero, displays 1 and 99, caps at 99+ and hides unknown session state',
      (tester) async {
    var count = 0;
    final repo = CenterFixture()..count = () async => count;
    final c = make(repo);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            appBar: AppBar(actions: [NotificationBell(controller: c)]))));
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    for (final value in [1, 99, 125]) {
      count = value;
      await c.loadCount();
      await tester.pumpAndSettle();
      expect(find.text(value > 99 ? '99+' : '$value'), findsOneWidget);
      expect(tester.widget<Badge>(find.byType(Badge)).backgroundColor,
          AppTheme.errorColor);
    }
    c.clear();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'returning from any route reloads the bell immediately and covered bells do not poll',
      (tester) async {
    var count = 1;
    final repo = CenterFixture()..count = () async => count;
    final c = make(repo);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            appBar: AppBar(actions: [NotificationBell(controller: c)]),
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => Navigator.of(ctx).pushNamed('/other'),
                    child: const Text('Mở hồ sơ')))),
        routes: {
          '/other': (_) => Scaffold(appBar: AppBar(), body: const Text('Hồ sơ'))
        }));
    await tester.pumpAndSettle();
    expect(repo.countCalls, 1);
    await tester.tap(find.text('Mở hồ sơ'));
    await tester.pumpAndSettle();
    count = 7;
    await tester.pump(const Duration(seconds: 31));
    expect(repo.countCalls, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repo.countCalls, 2);
    expect(find.text('7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'resume refreshes only the visible bell when Feed and Profile are both mounted',
      (tester) async {
    final repo = CenterFixture();
    final c = make(repo);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            appBar: AppBar(actions: [NotificationBell(controller: c)]),
            body: Builder(
                builder: (ctx) => TextButton(
                    onPressed: () => Navigator.of(ctx).pushNamed('/profile'),
                    child: const Text('Mở hồ sơ')))),
        routes: {
          '/profile': (_) => Scaffold(
              appBar: AppBar(actions: [NotificationBell(controller: c)]))
        }));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở hồ sơ'));
    await tester.pumpAndSettle();
    final before = repo.countCalls;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(repo.countCalls, before + 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'center does not mark all read and shows real types without debug IDs',
      (tester) async {
    final repo = CenterFixture()
      ..list = (_) async => inbox(
          [notice(), notice(id: 8, requestId: 11, read: true, accepted: true)]);
    final c = make(repo);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme, home: NotificationsScreen(controller: c)));
    await tester.pumpAndSettle();
    expect(repo.reads, 0);
    expect(repo.pages, [0]);
    expect(repo.countCalls, 1);
    expect(find.textContaining('Thông báo #'), findsNothing);
    expect(find.text('Đã gửi cho bạn một lời mời kết bạn.'), findsOneWidget);
    expect(find.text('Đã chấp nhận lời mời kết bạn của bạn.'), findsOneWidget);
    expect(find.text('Tin nhắn'), findsOneWidget);
    expect(find.text('Đọc tất cả'), findsNothing);
    expect(
        find.byKey(const ValueKey('notification-unread-dot')), findsOneWidget);
    final cards = tester
        .widgetList<Card>(find.descendant(
            of: find.byType(FriendNotificationCard),
            matching: find.byType(Card)))
        .toList();
    expect(cards.map((c) => c.color),
        [CommunityTheme.primaryTint, CommunityTheme.surfaceColor]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'pending notification opens D3 incoming requests and refreshes on return',
      (tester) async {
    var read = false;
    final repo = CenterFixture()
      ..read = (_) async {
        read = true;
      };
    repo.list = (_) async => inbox([notice(requestId: 99, read: read)]);
    repo.count = () async => read ? 0 : 1;
    final requestsRepo = RequestsFixture();
    final requests = FriendRequestController(requestsRepo);
    final c = make(repo, requests);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: NotificationsScreen(controller: c),
        onGenerateRoute: (settings) {
          expect(settings.name, '/friend-requests');
          expect(settings.arguments, isNull);
          return MaterialPageRoute(
              builder: (_) => FriendRequestsScreen(controller: requests));
        }));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã gửi cho bạn một lời mời kết bạn.'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendRequestsScreen), findsOneWidget);
    expect(repo.reads, 1);
    expect(c.unreadCount, 0);
    final before = repo.pages.length;
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repo.pages.length, before + 1);
    expect(find.text('0 chưa đọc'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-unread-dot')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'blocked or canceled request fetched after tapping cannot expose Accept or Reject',
      (tester) async {
    final requests = FriendRequestController(RequestsFixture()
      ..detail = (_) async =>
          throw ApiException('Không tìm thấy lời mời.', statusCode: 404));
    final repo = CenterFixture()..list = (_) async => inbox([notice()]);
    final c = make(repo, requests);
    await tester.pumpWidget(MaterialApp(
        home: NotificationsScreen(controller: c),
        onGenerateRoute: (_) => MaterialPageRoute(
            builder: (_) => IncomingRequestScreen(
                controller: requests, requestId: 10, requestVersion: 4))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã gửi cho bạn một lời mời kết bạn.'));
    await tester.pumpAndSettle();
    expect(find.text('Chấp nhận'), findsNothing);
    expect(find.text('Từ chối'), findsNothing);
    expect(find.text('Không tìm thấy lời mời.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets(
        '360px incoming buttons have equal stable dimensions, including processing at scale $scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final gate = Completer<RelationshipModel>();
      final repo = RequestsFixture()..respondTo = (_, __, ___) => gate.future;
      final c = FriendRequestController(repo);
      addTearDown(c.dispose);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
              data: MediaQueryData(
                  size: const Size(360, 800),
                  textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                  body: ListenableBuilder(
                      listenable: c,
                      builder: (_, __) => Padding(
                          padding: const EdgeInsets.all(16),
                          child: FriendRequestCard(
                              request: request(10),
                              incoming: true,
                              controller: c)))))));
      final accept = find.widgetWithText(FilledButton, 'Chấp nhận'),
          reject = find.widgetWithText(OutlinedButton, 'Từ chối');
      final a = tester.getRect(accept),
          b = tester.getRect(reject),
          card = tester.getRect(find.byType(Card));
      expect(a.width, closeTo(b.width, 0.01));
      expect(a.height, b.height);
      expect(a.top, b.top);
      expect(a.left, lessThan(b.left));
      expect(tester.takeException(), isNull);
      await tester.tap(accept);
      await tester.pump();
      expect(tester.widget<FilledButton>(accept).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(reject).onPressed, isNull);
      expect(tester.getRect(accept), a);
      expect(tester.getRect(reject), b);
      expect(tester.getRect(find.byType(Card)), card);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      gate.complete(const RelationshipModel(
          userId: 2, state: RelationshipState.friends, version: 5));
      await tester.pumpAndSettle();
      expect(repo.actions.length, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
      '360px notification cards wrap long current sender names and metadata at large text size',
      (tester) async {
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
            data: const MediaQueryData(
                size: Size(360, 1000), textScaler: TextScaler.linear(2)),
            child: Scaffold(
                body: ListView(padding: const EdgeInsets.all(16), children: [
              FriendNotificationCard(
                  notification: notice(
                      name: 'Nguyễn Thị Người Gửi Có Tên Dài Trên Cirvia'),
                  opening: false,
                  onOpen: () {})
            ])))));
    expect(tester.takeException(), isNull);
  });
}
