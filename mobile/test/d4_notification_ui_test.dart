import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/notices/domain/models/friend_notification_model.dart';
import 'package:cirvia_mobile/features/notices/presentation/controllers/friend_notification_controller.dart';
import 'package:cirvia_mobile/features/notices/presentation/screens/notifications_screen.dart';
import 'package:cirvia_mobile/features/notices/presentation/widgets/friend_notification_card.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'friend_request_test.dart' show RequestsFixture;
import 'notification_center_test.dart' show CenterFixture, notice, inbox;

void main() {
  FriendNotificationController make(CenterFixture repo) {
    final requests = FriendRequestController(RequestsFixture());
    final controller = FriendNotificationController(repo, requests);
    addTearDown(() {
      controller.dispose();
      requests.dispose();
    });
    return controller;
  }

  Future<void> show(WidgetTester tester, FriendNotificationController c,
      {double scale = 1, Map<String, WidgetBuilder> routes = const {}}) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        routes: routes,
        home: MediaQuery(
            data: MediaQueryData(
                size: tester.view.physicalSize,
                textScaler: TextScaler.linear(scale)),
            child: NotificationsScreen(controller: c))));
    await tester.pumpAndSettle();
  }

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets(
          'D4 $width dp scale $scale wraps sender, pill and CTA without overflow',
          (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final repo = CenterFixture();
        repo.count = () async => 123456;
        repo.list = (_) async => inbox([
              notice(
                  name:
                      'Nguyễn Thị Người Gửi Có Tên Rất Dài Trên Cộng Đồng Cirvia')
            ]);
        await show(tester, make(repo), scale: scale);
        expect(find.text('123456 chưa đọc'), findsOneWidget);
        expect(find.text('Đọc tất cả'), findsNothing);
        final action = find.widgetWithText(FilledButton, 'Xem lời mời kết bạn');
        expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
        expect(tester.getRect(action).right, lessThanOrEqualTo(width - 16));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
      'all tab keeps read and unread records and real pagination without marking read',
      (tester) async {
    final repo = CenterFixture()..count = () async => 1;
    repo.list = (page) async => PaginatedResult(
        items: [page == 0 ? notice(read: true) : notice(id: 8)],
        totalElements: 2,
        totalPages: 2,
        currentPage: page);
    await show(tester, make(repo));
    expect(find.text('Tin nhắn'), findsOneWidget);
    expect(find.byType(FriendNotificationCard), findsOneWidget);
    await tester.tap(find.text('Xem thêm'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendNotificationCard), findsNWidgets(2));
    expect(repo.pages, [0, 1]);
    expect(repo.reads, 0);
    expect(find.text('Bạn đã xem hết thông báo'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'chat tab is separate from empty community notifications and count failures',
      (tester) async {
    final repo = CenterFixture();
    repo.list = (_) async => inbox([]);
    repo.count = () async => 0;
    final c = make(repo);
    await show(tester, c);
    expect(find.text('Bạn chưa có thông báo nào'), findsOneWidget);
    await tester.tap(find.text('Tin nhắn'));
    await tester.pumpAndSettle();
    expect(find.text('Không thể tải tin nhắn trong phiên này.'), findsOneWidget);
    repo.count =
        () async => throw ApiException('Không cập nhật được số chưa đọc.');
    await c.loadCount();
    await tester.pumpAndSettle();
    expect(find.text('Bạn đã xem hết thông báo'), findsNothing);
    expect(find.text('— chưa đọc'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'initial loading has skeleton semantics, error has working retry and refresh never marks read',
      (tester) async {
    final gate = Completer<PaginatedResult<FriendNotificationModel>>();
    final repo = CenterFixture()..list = (_) => gate.future;
    final c = make(repo);
    await tester
        .pumpWidget(MaterialApp(home: NotificationsScreen(controller: c)));
    await tester.pump();
    expect(find.bySemanticsLabel('Đang tải thông báo'), findsOneWidget);
    expect(find.byType(FriendNotificationCard), findsNothing);
    gate.completeError(ApiException('Mất kết nối mạng.'));
    await tester.pumpAndSettle();
    expect(find.text('Mất kết nối mạng.'), findsOneWidget);
    repo.list = (_) async => inbox([notice()]);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendNotificationCard), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(repo.pages.length, greaterThanOrEqualTo(3));
    expect(repo.reads, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'read in flight keeps card and CTA geometry and duplicate taps submit only once',
      (tester) async {
    final gate = Completer<void>();
    final repo = CenterFixture()..read = (_) => gate.future;
    final c = make(repo);
    var navigations = 0;
    await show(tester, c, routes: {
      '/friend-requests': (_) {
        navigations++;
        return const Scaffold(body: Text('D3'));
      }
    });
    final action = find.widgetWithText(FilledButton, 'Xem lời mời kết bạn');
    final before = tester.getRect(find.byType(FriendNotificationCard));
    final button = tester.getRect(action);
    await tester.tap(action);
    await tester.pump();
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
    expect(tester.getRect(find.byType(FriendNotificationCard)), before);
    expect(tester.getRect(action), button);
    await tester.tap(find.text('Đã gửi cho bạn một lời mời kết bạn.'));
    expect(repo.reads, 1);
    gate.complete();
    await tester.pumpAndSettle();
    expect(navigations, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'processed request has no CTA and accepted notification opens actual public profile',
      (tester) async {
    final repo = CenterFixture()
      ..list = (_) async =>
          inbox([notice(actionable: false), notice(id: 8, accepted: true)]);
    final c = make(repo);
    Object? profile;
    await tester.pumpWidget(MaterialApp(
        home: NotificationsScreen(controller: c),
        onGenerateRoute: (settings) {
          expect(settings.name, '/public-profile');
          profile = settings.arguments;
          return MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('Hồ sơ')));
        }));
    await tester.pumpAndSettle();
    expect(find.text('Xem lời mời kết bạn'), findsNothing);
    expect(find.textContaining('Thông báo #'), findsNothing);
    await tester.tap(find.text('Đã chấp nhận lời mời kết bạn của bạn.'));
    await tester.pumpAndSettle();
    expect(profile, 2);
    expect(repo.reads, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
