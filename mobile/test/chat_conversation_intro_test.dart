import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/chat_fixture.dart';

void main() {
  Widget buildApp(
    ChatConversationController controller, {
    bool dark = false,
    List<RouteSettings>? routes,
  }) =>
      MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: ChatConversationScreen(controller: controller),
        onGenerateRoute: (settings) {
          routes?.add(settings);
          return MaterialPageRoute(
            builder: (_) => Scaffold(body: Text('Route ${settings.name}')),
          );
        },
      );

  for (final dark in [false, true]) {
    testWidgets(
        'empty conversation aligns intro at top and opens profile (dark=$dark)',
        (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = ChatFixture()
        ..summary = chatConversation(last: 0)
        ..history = (_) async => const ChatMessageSlice([], false, null);
      final inbox = ChatInboxController(repo)..bindSession(1);
      final chat = ChatConversationController(10, inbox);
      final routes = <RouteSettings>[];

      await tester.pumpWidget(buildApp(chat, dark: dark, routes: routes));
      await tester.pumpAndSettle();

      final intro = find.byKey(const ValueKey('conversation-intro'));
      final composer = find.byKey(const ValueKey('chat-composer'));
      expect(intro, findsOneWidget);
      expect(find.byKey(const ValueKey('conversation-intro-empty-hint')),
          findsOneWidget);
      expect(find.text('Bạn bè trên Cirvia'), findsOneWidget);
      expect(find.text('Xem trang cá nhân'), findsOneWidget);
      // Intro must be near the top (well above the midpoint of the viewport).
      expect(tester.getTopLeft(intro).dy, lessThan(200));
      expect(tester.getBottomLeft(intro).dy,
          lessThan(tester.getTopLeft(composer).dy - 200));

      await tester
          .tap(find.byKey(const ValueKey('conversation-intro-profile-button')));
      await tester.pumpAndSettle();
      expect(routes.last.name, '/public-profile');
      expect(routes.last.arguments, 2);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      inbox.dispose();
    });
  }

  testWidgets(
      'short conversation (1-3 messages) stays top-aligned directly below intro without empty void',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = ChatFixture()
      ..history = (_) async => ChatMessageSlice([
            chatMessage(3, body: 'Tin thứ 3', sender: 1),
            chatMessage(2, body: 'Tin thứ 2', sender: 2),
            chatMessage(1, body: 'Tin đầu tiên', sender: 1),
          ], false, null);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final chat = ChatConversationController(10, inbox);

    await tester.pumpWidget(buildApp(chat));
    await tester.pumpAndSettle();

    final intro = find.byKey(const ValueKey('conversation-intro'));
    final firstMsg = find.byKey(const ValueKey('message-1'));
    final lastMsg = find.byKey(const ValueKey('message-3'));
    final composer = find.byKey(const ValueKey('chat-composer'));

    expect(intro, findsOneWidget);
    expect(find.byKey(const ValueKey('conversation-intro-empty-hint')),
        findsNothing);
    expect(tester.getTopLeft(intro).dy, lessThan(200));
    // First message appears directly below intro (no large empty gap).
    expect(tester.getTopLeft(firstMsg).dy - tester.getBottomLeft(intro).dy,
        lessThan(40));
    // Chronological order: message 1 above message 3.
    expect(
        tester.getTopLeft(firstMsg).dy, lessThan(tester.getTopLeft(lastMsg).dy));
    // Short conversation is NOT forced down to the composer at bottom.
    expect(tester.getBottomLeft(lastMsg).dy,
        lessThan(tester.getTopLeft(composer).dy - 100));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    inbox.dispose();
  });

  testWidgets(
      'sending first message transitions smoothly from empty intro to message below intro and survives keyboard toggle',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    final repo = ChatFixture()
      ..summary = chatConversation(last: 0)
      ..history = (_) async => const ChatMessageSlice([], false, null);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final chat = ChatConversationController(10, inbox);

    await tester.pumpWidget(buildApp(chat));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('conversation-intro-empty-hint')),
        findsOneWidget);

    // Simulate keyboard opening.
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pump();
    await tester.enterText(
        find.byKey(const ValueKey('chat-message-input')), 'Xin chào 👋');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pumpAndSettle();

    // Simulate keyboard closing.
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('conversation-intro')), findsOneWidget);
    expect(find.byKey(const ValueKey('conversation-intro-empty-hint')),
        findsNothing);
    expect(find.text('Xin chào 👋'), findsOneWidget);
    final introBottom = tester
        .getBottomLeft(find.byKey(const ValueKey('conversation-intro')))
        .dy;
    final sentTop = tester.getTopLeft(find.text('Xin chào 👋')).dy;
    expect(sentTop, greaterThan(introBottom));
    expect(sentTop - introBottom, lessThan(80));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    inbox.dispose();
  });

  testWidgets(
      'paginated long conversation hides intro until true beginning and never fabricates relationship when canSend is false',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = ChatFixture()
      ..summary = chatConversation(canSend: false)
      ..history = (_) async => ChatMessageSlice(
            List.generate(
                20, (i) => chatMessage(20 - i, body: 'Tin nhắn #${20 - i}')),
            true,
            1,
          );
    final inbox = ChatInboxController(repo)..bindSession(1);
    final chat = ChatConversationController(10, inbox);

    await tester.pumpWidget(buildApp(chat));
    await tester.pumpAndSettle();

    // Latest message is visible; intro is NOT rendered while hasMore is true.
    expect(find.text('Tin nhắn #20'), findsOneWidget);
    expect(find.byKey(const ValueKey('conversation-intro')), findsNothing);
    expect(find.text('Bạn bè trên Cirvia'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    inbox.dispose();
  });
}
