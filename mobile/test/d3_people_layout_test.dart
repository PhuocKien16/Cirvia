import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/friend_requests_screen.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/screens/friends_screen.dart';
import 'package:cirvia_mobile/features/friends/presentation/widgets/friend_card.dart';
import 'package:cirvia_mobile/features/friends/domain/models/friend_model.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/features/user_search/presentation/controllers/user_search_controller.dart';
import 'package:cirvia_mobile/features/user_search/presentation/screens/user_search_screen.dart';
import 'package:cirvia_mobile/features/user_search/presentation/widgets/user_search_card.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:cirvia_mobile/shared/widgets/community_page.dart';
import 'friend_request_test.dart' show RequestsFixture, relation, page;
import 'user_search_test.dart' show SearchRepositoryFixture;
import 'support/community_test_font.dart';
import 'friends_management_test.dart' show FriendsFixture;

void viewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget app(Widget child, double scale) => MaterialApp(
      theme: AppTheme.lightTheme.copyWith(
          textTheme:
              AppTheme.lightTheme.textTheme.apply(fontFamily: 'D3Roboto')),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: child,
    );

void main() {
  setUpAll(loadCommunityTestFont);
  for (final failed in [false, true]) {
    testWidgets(
        'D3 pending count stays unknown until real API response, failed=$failed',
        (tester) async {
      viewport(tester, 360);
      final pending = Completer<PaginatedResult<FriendRequestModel>>();
      final repo = RequestsFixture()..list = (_, __) => pending.future;
      final controller = FriendRequestController(repo);
      addTearDown(controller.dispose);
      await tester
          .pumpWidget(app(FriendRequestsScreen(controller: controller), 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('— lời mời'), findsOneWidget);
      expect(find.text('0 lời mời'), findsNothing);
      if (failed) {
        pending.completeError(ApiException('Không có mạng'));
      } else {
        pending.complete(const PaginatedResult(
            items: [], totalElements: 0, totalPages: 0, currentPage: 0));
      }
      await tester.pumpAndSettle();
      expect(find.text(failed ? '— lời mời' : '0 lời mời'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('D3 Friends real total and long row at $width / $scale',
          (tester) async {
        viewport(tester, width);
        final relationships = FriendRequestController(RequestsFixture());
        final repo = FriendsFixture()
          ..fetch = (_, __, ___) async => FriendsPage(
                  items: [
                    FriendModel(
                        userId: 2,
                        displayName:
                            'Nguyễn Hoàng Anh với tên tiếng Việt dài cần xuống dòng',
                        bio: 'Tiểu sử thật có dấu từ dữ liệu người dùng',
                        friendsSince: DateTime.utc(2026, 1, 2),
                        version: 4)
                  ],
                  totalElements: 1,
                  totalPages: 1,
                  currentPage: 0,
                  totalFriends: 23);
        final controller = FriendsController(repo, relationships);
        addTearDown(() {
          controller.dispose();
          relationships.dispose();
        });
        await tester
            .pumpWidget(app(FriendsScreen(controller: controller), scale));
        await tester.pumpAndSettle();
        expect(find.text('23 bạn bè'), findsOneWidget);
        expect(find.byTooltip('Xóa tìm kiếm'), findsNothing);
        final row = tester.getRect(find.byType(FriendCard));
        expect(row.left, 16);
        expect(row.right, width - 16);
        expect(find.byTooltip('Tùy chọn bạn bè'), findsOneWidget);
        final nav =
            tester.getRect(find.byKey(const ValueKey('main-nav-create')));
        expect(nav.height, 60);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
          'D3 Requests balanced segments and stable paired buttons $width / $scale',
          (tester) async {
        viewport(tester, width);
        final pending = Completer<RelationshipModel>();
        final repo = RequestsFixture();
        repo.list = (incoming, _) async => page([10], incoming: incoming);
        repo.respondTo = (_, __, ___) => pending.future;
        final controller = FriendRequestController(repo);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
            app(FriendRequestsScreen(controller: controller), scale));
        await tester.pumpAndSettle();
        expect(find.text('2 lời mời'), findsOneWidget);
        final tabTargets = find.descendant(
            of: find.byType(TabBar), matching: find.byType(InkWell));
        final received = tester.getRect(tabTargets.at(0));
        final sent = tester.getRect(tabTargets.at(1));
        expect(received.size, sent.size);
        final accept = find.byKey(const ValueKey('request-accept-10'));
        final reject = find.byKey(const ValueKey('request-reject-10'));
        final a = tester.getRect(accept), r = tester.getRect(reject);
        expect(a.size, r.size);
        expect(a.top, r.top);
        expect(a.right + 8, r.left);
        expect(a.height, closeTo(48 * scale, .001));
        expect(tester.getCenter(find.text('Chấp nhận')).dy,
            tester.getCenter(find.text('Từ chối')).dy);
        await tester.tap(accept);
        await tester.pump();
        expect(tester.getRect(accept), a);
        expect(tester.getRect(reject), r);
        expect(tester.widget<FilledButton>(accept).onPressed, isNull);
        expect(tester.widget<OutlinedButton>(reject).onPressed, isNull);
        expect(repo.actions, [(10, 4, FriendRequestAction.accept)]);
        pending.complete(relation(RelationshipState.friends));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Đã gửi'));
        await tester.pumpAndSettle();
        expect(find.text('Hủy lời mời'), findsOneWidget);
        expect(find.text('Chấp nhận'), findsNothing);
        expect(find.text('Từ chối'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('D3 Search hierarchy and long names at $width / $scale',
          (tester) async {
        viewport(tester, width);
        final relationships = FriendRequestController(RequestsFixture());
        final repository = SearchRepositoryFixture()
          ..fetch = (_, __) async => const PaginatedResult(items: [
                UserSearchModel(
                    id: 2,
                    displayName:
                        'Nguyễn Thị Hoàng Anh với tên tiếng Việt rất dài',
                    bio:
                        'Tiểu sử thật nhiều dấu và nội dung dài cần xuống dòng.')
              ], totalElements: 1, totalPages: 1, currentPage: 0);
        final controller =
            UserSearchController(repository, relationships: relationships);
        addTearDown(() {
          controller.dispose();
          relationships.dispose();
        });
        await tester
            .pumpWidget(app(UserSearchScreen(controller: controller), scale));
        expect(find.byTooltip('Xóa tìm kiếm'), findsNothing);
        await tester.enterText(find.byType(TextField), 'Nguyễn');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(find.text('Khám phá mọi người'), findsOneWidget);
        expect(find.text('Kết quả tìm kiếm'), findsOneWidget);
        expect(find.text('Kết bạn'), findsOneWidget);
        final field = tester.getRect(find.byType(TextField));
        expect(tester.widget<TextField>(find.byType(TextField)).cursorColor,
            CommunityTheme.primaryColor);
        final heading = tester.getRect(find.text('Kết quả tìm kiếm'));
        final card = tester.getRect(find.byType(UserSearchCard));
        final action =
            tester.getRect(find.byKey(const ValueKey('relationship-action-2')));
        expect(heading.top, greaterThan(field.bottom));
        expect(card.top, greaterThan(heading.bottom));
        expect(card.left, 16);
        expect(card.right, width - 16);
        expect(action.right, lessThanOrEqualTo(card.right));
        expect(action.height, closeTo(44 * scale, .001));
        expect(repository.calls, [('Nguyễn', 0)]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
      for (final state in RelationshipState.values) {
        testWidgets('D3 compact relationship $state at $width / $scale',
            (tester) async {
          viewport(tester, width);
          final repository = RequestsFixture()
            ..read = (_) async => relation(state);
          final relationships = FriendRequestController(repository);
          addTearDown(relationships.dispose);
          await tester.pumpWidget(app(
              CommunityPage(
                  builder: (_) => Scaffold(
                      body: Padding(
                          padding: const EdgeInsets.all(16),
                          child: UserSearchCard(
                              user: const UserSearchModel(
                                  id: 2,
                                  displayName:
                                      'Tên dài tiếng Việt có dấu cần xuống dòng'),
                              relationships: relationships,
                              onTap: () {})))),
              scale));
          await tester.pumpAndSettle();
          final button = tester.widget<FilledButton>(
              find.byKey(const ValueKey('relationship-action-2')));
          if (state == RelationshipState.friends) {
            expect(button.onPressed, isNull);
            expect(
                button.style!.backgroundColor!.resolve({WidgetState.disabled}),
                CommunityTheme.primaryTint);
          }
          if (state == RelationshipState.unavailable) {
            expect(button.onPressed, isNull);
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }

  testWidgets(
      'D3 Search send keeps geometry, disables pending and waits for server',
      (tester) async {
    viewport(tester, 360);
    final pending = Completer<RelationshipModel>();
    final repo = RequestsFixture()..send = (_) => pending.future;
    final relationships = FriendRequestController(repo);
    addTearDown(relationships.dispose);
    await tester.pumpWidget(app(
        CommunityPage(
            builder: (_) => Scaffold(
                body: Padding(
                    padding: const EdgeInsets.all(16),
                    child: UserSearchCard(
                        user: const UserSearchModel(
                            id: 2, displayName: 'Người dùng từ API'),
                        relationships: relationships,
                        onTap: () {})))),
        1));
    await tester.pumpAndSettle();
    final finder = find.byKey(const ValueKey('relationship-action-2'));
    final size = tester.getSize(finder);
    await tester.tap(finder);
    await tester.pump();
    expect(tester.getSize(finder), size);
    expect(tester.widget<FilledButton>(finder).onPressed, isNull);
    expect(repo.sends, 1);
    pending.complete(relation(RelationshipState.requestSent));
    await tester.pumpAndSettle();
    expect(find.text('Đã gửi lời mời'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
