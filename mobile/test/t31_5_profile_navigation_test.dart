import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/features/feed/presentation/screens/feed_screen.dart';
import 'package:cirvia_mobile/features/friends/presentation/screens/friends_screen.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:cirvia_mobile/shared/widgets/bottom_nav_bar.dart';
import 'profile_layout_test.dart' show ProfileHarness;
import 'friends_management_test.dart' show state;
import 'support/chat_fixture.dart';

void main() {
  for (final origin in ['/feed', '/friends', '/chat']) {
    testWidgets(
        '$origin entry keeps original navigation; Back and tab switches reuse routes',
        (tester) async {
      final h = ProfileHarness(public: true);
      h.requestsRepo.read = (_) async => state(RelationshipState.friends);
      h.postsRepo.posts = [
        const PostModel(
            id: 2,
            authorId: 2,
            authorDisplayName: 'Auteur',
            authorEmail: '',
            text: 'Contenu',
            likeCount: 0,
            commentCount: 0,
            isLiked: false)
      ];
      final inbox = ChatInboxController(ChatFixture())..bindSession(1);
      final nav = GlobalKey<NavigatorState>();
      final counts = <String?, int>{};
      Route<dynamic> route(RouteSettings settings) {
        counts.update(settings.name, (n) => n + 1, ifAbsent: () => 1);
        return MaterialPageRoute(
            settings: settings,
            builder: (_) {
              switch (settings.name) {
                case '/feed':
                  return FeedScreen(
                      authController: h.auth,
                      postController: h.posts,
                      notificationController: h.notices);
                case '/friends':
                  return FriendsScreen(controller: h.friends);
                case '/chat':
                  return ChatInboxScreen(controller: inbox);
                case '/chat-conversation':
                  return ChatConversationScreen(
                      controller: ChatConversationController(10, inbox));
                case '/public-profile':
                  return ProfileScreen(
                      authController: h.auth,
                      profileController: h.profile,
                      postController: h.posts,
                      friendRequestController: h.requests,
                      friendsController: h.friends,
                      notificationController: h.notices,
                      blockingController: h.blocking,
                      chatController: inbox);
                default:
                  return const Scaffold(body: Text('Other tab'));
              }
            });
      }

      await tester.pumpWidget(CirviaApp(
          authController: h.auth,
          navigatorKey: nav,
          routeFactory: route,
          initialRoute: origin));
      await tester.pumpAndSettle();
      if (origin == '/chat') {
        await tester.tap(find.text('Bạn Cirvia'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomNavBar), findsNothing);
      }
      final previous = tester.element(find.byType(Scaffold).first);
      await tester.tap(find
          .text(origin == '/feed'
              ? 'Auteur'
              : origin == '/friends'
                  ? 'Bạn 2'
                  : 'Bạn Cirvia')
          .last);
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byType(BottomNavBar), findsOneWidget);
      expect(
          tester.widget<BottomNavBar>(find.byType(BottomNavBar)).currentIndex,
          origin == '/feed'
              ? 0
              : origin == '/friends'
                  ? 4
                  : 3);
      if (origin == '/friends') {
        await tester.tap(find.byKey(const ValueKey('main-nav-3')));
        await tester.pumpAndSettle();
        expect(find.byType(ChatInboxScreen), findsOneWidget);
        expect(counts['/chat'], 1);
      }
      if (origin == '/friends') {
        nav.currentState!
            .pop(); // Android Back: inbox intentionally has no leading button.
      } else {
        await tester.pageBack();
      }
      await tester.pumpAndSettle();
      expect(previous.mounted, isTrue);
      expect(find.byType(ProfileScreen), findsNothing);
      // Back preserves the actual source screen and its existing state.
      expect(counts[origin], 1);
      if (origin == '/chat') expect(find.byType(BottomNavBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      inbox.dispose();
      h.dispose();
    });
  }

  testWidgets(
      'public root initializes Home context and switches to authenticated tab',
      (tester) async {
    final h = ProfileHarness(public: true);
    h.requestsRepo.read = (_) async => state(RelationshipState.friends);
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/public-profile',
        routeFactory: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => settings.name == '/public-profile'
                ? ProfileScreen(
                    authController: h.auth,
                    profileController: h.profile,
                    postController: h.posts,
                    friendRequestController: h.requests,
                    friendsController: h.friends,
                    notificationController: h.notices,
                    blockingController: h.blocking)
                : Scaffold(appBar: AppBar(), body: Text(settings.name!)))));
    await tester.pumpAndSettle();
    expect(
        tester.widget<BottomNavBar>(find.byType(BottomNavBar)).currentIndex, 0);
    await tester.tap(find.byKey(const ValueKey('main-nav-3')));
    await tester.pumpAndSettle();
    expect(find.text('/chat'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
    await tester.pumpWidget(const SizedBox());
    h.dispose();
  });
}
