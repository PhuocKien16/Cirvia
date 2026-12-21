import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/start_chat_button.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:cirvia_mobile/features/notices/presentation/screens/notifications_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/widgets/bottom_nav_bar.dart';
import 'package:cirvia_mobile/shared/widgets/chat_unread_scope.dart';
import 'profile_layout_test.dart' show ProfileHarness;
import 'friends_management_test.dart' show state;
import 'support/chat_fixture.dart';

void main() {
  for (final mode in [
    'accepted',
    'notFriends',
    'requestSent',
    'blocked',
    'unknown',
    'own'
  ]) {
    testWidgets('message profile entry respects actual relationship: $mode',
        (tester) async {
      tester.view.physicalSize = const Size(360, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final h = ProfileHarness(public: mode != 'own');
      final gate = Completer<RelationshipModel>();
      h.requestsRepo.read = (_) async => mode == 'unknown'
          ? await gate.future
          : mode == 'blocked'
              ? const RelationshipModel(
                  userId: 2,
                  state: RelationshipState.unavailable,
                  blockedByMe: true)
              : state(mode == 'accepted'
                  ? RelationshipState.friends
                  : mode == 'requestSent'
                      ? RelationshipState.requestSent
                      : RelationshipState.notFriends);
      final repo = ChatFixture(),
          inbox = ChatInboxController(repo)..bindSession(1);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: ProfileScreen(
              authController: h.auth,
              profileController: h.profile,
              postController: h.posts,
              friendRequestController: h.requests,
              friendsController: h.friends,
              notificationController: h.notices,
              blockingController: h.blocking,
              chatController: inbox),
          onGenerateRoute: (settings) {
            expect(settings.name, '/chat-conversation');
            expect(settings.arguments, 10);
            return MaterialPageRoute(
                builder: (_) => Scaffold(
                    appBar: AppBar(), body: const Text('Chat thật được chọn')));
          }));
      if (mode == 'unknown') {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      } else {
        await tester.pumpAndSettle();
      }
      expect(find.byType(StartChatButton),
          mode == 'accepted' ? findsOneWidget : findsNothing);
      if (mode == 'accepted') {
        await tester.ensureVisible(find.byType(StartChatButton));
        await tester.tap(find.byType(StartChatButton));
        await tester.pumpAndSettle();
        expect(repo.starts, 1);
        expect(find.text('Chat thật được chọn'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(ProfileScreen), findsOneWidget);
      }
      if (!gate.isCompleted) gate.complete(state(RelationshipState.notFriends));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      inbox.dispose();
      h.dispose();
    });
  }
  testWidgets(
      'D4 chat tab opens canonical conversation without marking chat/community read; badge stays separate',
      (tester) async {
    final h = ProfileHarness();
    final chat = ChatFixture()..summary = chatConversation(unread: 7);
    final inbox = ChatInboxController(chat)..bindSession(1);
    final routes = <RouteSettings>[];
    await tester.pumpWidget(ChatUnreadScope(
        unread: inbox.unreadTotal,
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
                body: NotificationsScreen(
                    controller: h.notices, chatController: inbox),
                bottomNavigationBar: BottomNavBar(
                    currentIndex: 0, onTap: (_) {}, onCreateTap: () {})),
            onGenerateRoute: (settings) {
              routes.add(settings);
              return MaterialPageRoute(
                  builder: (_) => Scaffold(
                      appBar: AppBar(),
                      body: const Text('Đúng cuộc trò chuyện')));
            })));
    await tester.pumpAndSettle();
    expect(find.text('Chưa đọc'), findsNothing);
    expect(inbox.unreadTotal.value, 7);
    final bellCount = h.notices.unreadCount;
    await tester.tap(find.text('Tin nhắn'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn Cirvia'), findsOneWidget);
    expect(chat.reads, 0);
    expect(h.notices.unreadCount, bellCount);
    expect(inbox.unreadTotal.value, 7);
    await tester.tap(find.text('Bạn Cirvia'));
    await tester.pumpAndSettle();
    expect(routes.single.name, '/chat-conversation');
    expect(routes.single.arguments, 10);
    expect(chat.reads, 0);
    await tester.pumpWidget(const SizedBox());
    inbox.dispose();
    h.dispose();
  });
}
