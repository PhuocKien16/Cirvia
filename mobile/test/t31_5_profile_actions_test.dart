import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/start_chat_button.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/widgets/unfriend_menu.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'friend_request_test.dart' show RequestsFixture;
import 'friends_management_test.dart' show FriendsFixture, state;
import 'profile_layout_test.dart' show ProfileHarness;
import 'support/chat_fixture.dart';

void main() {
  for (final width in [360.0, 393.0, 412.0]) {
    testWidgets(
        'friend actions aligned at $width with large text; cancel and unfriend',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final h = ProfileHarness(public: true);
      h.requestsRepo.read = (_) async => state(RelationshipState.friends);
      final repo = FriendsFixture();
      final friends = FriendsController(repo, h.requests);
      final inbox = ChatInboxController(ChatFixture())..bindSession(1);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!),
          home: ProfileScreen(
              authController: h.auth,
              profileController: h.profile,
              postController: h.posts,
              friendRequestController: h.requests,
              friendsController: friends,
              notificationController: h.notices,
              blockingController: h.blocking,
              chatController: inbox)));
      await tester.pumpAndSettle();
      final menu = find.byKey(const ValueKey('profile-friends-menu'));
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      final left = tester.getRect(menu),
          right = tester.getRect(find.byType(StartChatButton));
      expect(left.top, right.top);
      expect(left.height, right.height);
      expect(left.width, right.width);
      expect(right.left - left.right, 10);
      expect(find.descendant(of: menu, matching: find.byIcon(Icons.more_horiz)),
          findsNothing);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Hủy kết bạn')).dy,
          greaterThan(left.bottom));
      await tester.tap(find.text('Hủy kết bạn'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn có chắc muốn hủy kết bạn với Người dùng từ API?'),
          findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(repo.removals, isEmpty);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy kết bạn'));
      await tester.pumpAndSettle();
      h.requestsRepo.read = (_) async => state(RelationshipState.notFriends);
      await tester.tap(find.widgetWithText(FilledButton, 'Hủy kết bạn'));
      await tester.pumpAndSettle();
      expect(repo.removals, [(2, 1)]);
      expect(find.text('Kết bạn'), findsOneWidget);
      expect(find.byType(StartChatButton), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      inbox.dispose();
      friends.dispose();
      h.dispose();
    });
  }

  testWidgets(
      'failed unfriend preserves server state, exposes retry and locks duplicate taps',
      (tester) async {
    final requests = FriendRequestController(RequestsFixture());
    await requests.updateFriendship(
        2, () async => state(RelationshipState.friends));
    final gate = Completer<RelationshipModel>();
    final repo = FriendsFixture()..remove = (_, __) => gate.future;
    final friends = FriendsController(repo, requests);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: SizedBox(
                height: 48,
                width: 160,
                child: UnfriendMenu(
                    userId: 2,
                    controller: friends,
                    profileButton: true,
                    displayName: 'Shin')))));
    final menu = find.byKey(const ValueKey('profile-friends-menu'));
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy kết bạn'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hủy kết bạn'));
    await tester.pump();
    expect(tester.widget<PopupMenuButton<String>>(menu).enabled, isFalse);
    expect(await friends.unfriend(2, 1), isFalse);
    expect(repo.removals.length, 1);
    gate.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(requests.relationshipFor(2)!.state, RelationshipState.friends);
    expect(find.text('Thử lại'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn có chắc muốn hủy kết bạn với Shin?'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.removals.length, 1);
    await tester.pumpWidget(const SizedBox());
    friends.dispose();
    requests.dispose();
  });
}
