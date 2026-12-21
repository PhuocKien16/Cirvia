import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/shared_post_card.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_share_repository.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:cirvia_mobile/features/notices/presentation/screens/notifications_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:cirvia_mobile/shared/widgets/bottom_nav_bar.dart';
import 'package:cirvia_mobile/shared/widgets/chat_unread_scope.dart';
import 'profile_layout_test.dart' show ProfileHarness;
import 'friends_management_test.dart' show state;
import 'support/chat_fixture.dart';

void main() {
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await config.readAsString())['packages'] as List;
    final flutter = packages.singleWhere((p) => p['name'] == 'flutter');
    final sdk =
        Directory.fromUri(config.uri.resolve(flutter['rootUri'] as String))
            .parent
            .parent;
    final loader = FontLoader('CirviaPreviewRoboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      final bytes = await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
    final defaults = FontLoader('Roboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      final bytes = await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes();
      defaults.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await defaults.load();
    final icons = FontLoader('MaterialIcons');
    final bytes = await File.fromUri(sdk.uri.resolve(
            'bin/cache/artifacts/material_fonts/materialicons-regular.otf'))
        .readAsBytes();
    icons.addFont(Future.value(ByteData.sublistView(bytes)));
    await icons.load();
  });

  Future<void> capture(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview-boundary')));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final dir =
          await Directory('.dart_tool/t31_5-previews').create(recursive: true);
      await File('${dir.path}/$name.png')
          .writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
    });
  }

  for (final brightness in Brightness.values) {
    final palette = CommunityTheme.colors(brightness);
    ThemeData theme() {
      final base = brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme;
      // Material's explicit button/AppBar styles also need the real test font;
      // otherwise Flutter's test-only Ahem fallback renders solid glyph boxes.
      final actionText = base.filledButtonTheme.style!.textStyle!.resolve({})!;
      return base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'CirviaPreviewRoboto'),
          appBarTheme: base.appBarTheme.copyWith(
              titleTextStyle: base.appBarTheme.titleTextStyle!
                  .copyWith(fontFamily: 'CirviaPreviewRoboto')),
          filledButtonTheme: FilledButtonThemeData(
              style: base.filledButtonTheme.style!.copyWith(
                  textStyle: WidgetStatePropertyAll(actionText.copyWith(
                      fontFamily: 'CirviaPreviewRoboto')))));
    }

    for (final width in [360.0, 393.0, 412.0]) {
      testWidgets(
          'public Profile $brightness at $width keeps two actions and safe bottom navigation',
          (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final h = ProfileHarness(public: true);
        h.requestsRepo.read = (_) async => state(RelationshipState.friends);
        final inbox = ChatInboxController(ChatFixture())..bindSession(1);
        await tester.pumpWidget(RepaintBoundary(
            key: const ValueKey('preview-boundary'),
            child: ChatUnreadScope(
                unread: inbox.unreadTotal,
                child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: theme(),
                    home: ProfileScreen(
                        authController: h.auth,
                        profileController: h.profile,
                        postController: h.posts,
                        friendRequestController: h.requests,
                        friendsController: h.friends,
                        notificationController: h.notices,
                        blockingController: h.blocking,
                        chatController: inbox)))));
        await tester.pumpAndSettle();
        final menu = find.byKey(const ValueKey('profile-friends-menu'));
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
            palette.backgroundColor);
        expect(find.byType(BottomNavBar), findsOneWidget);
        expect(tester.getBottomLeft(menu).dy,
            lessThan(tester.getTopLeft(find.byType(BottomNavBar)).dy));
        expect(tester.takeException(), isNull);
        if (width == 360) {
          await capture(tester, 'profile-${brightness.name}-360');
        }
        await tester.pumpWidget(const SizedBox());
        inbox.dispose();
        h.dispose();
      });

      testWidgets(
          'text and shared cards $brightness at $width have contrast and no nested frame',
          (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(RepaintBoundary(
            key: const ValueKey('preview-boundary'),
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme(),
                home: Scaffold(
                    appBar: AppBar(title: const Text('Chat')),
                    body: ListView(children: [
                      ChatMessageBubble(
                          message: chatMessage(1, body: 'Tin nhắn văn bản'),
                          mine: false,
                          read: false),
                      ChatMessageBubble(
                          message:
                              chatMessage(2, body: 'Giữ màu Electric Blue'),
                          mine: true,
                          read: true),
                      for (final mine in [false, true])
                        ChatMessageBubble(
                            message: ChatMessage(
                                id: 3,
                                conversationId: 10,
                                sequence: 3,
                                senderId: 1,
                                clientMessageId: 'shared',
                                type: ChatMessageType.sharedPost,
                                sharedPostId: 80,
                                createdAt: chatEpoch,
                                readByRecipient: true),
                            mine: mine,
                            read: true,
                            media: SharedPostCard(
                                preview: SharedPostPreview(
                                    3,
                                    80,
                                    mine,
                                    mine ? 'Tác giả' : null,
                                    mine
                                        ? 'Nội dung được phép xem từ Backend.'
                                        : null,
                                    null))),
                    ])))));
        await tester.pumpAndSettle();
        final bubbles = tester
            .widgetList<Container>(
                find.byKey(const ValueKey('chat-text-bubble')))
            .toList();
        expect((bubbles.first.decoration as BoxDecoration).color,
            palette.receivedMessageColor);
        expect((bubbles.last.decoration as BoxDecoration).color,
            CommunityTheme.brandBlue);
        expect(find.text('Bài viết không còn khả dụng'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (width == 360) await capture(tester, 'chat-${brightness.name}-360');
      });
    }
    testWidgets('Notifications tabs and Chat unread badge survive $brightness',
        (tester) async {
      final h = ProfileHarness();
      final inbox = ChatInboxController(
          ChatFixture()..summary = chatConversation(unread: 7))
        ..bindSession(1);
      await tester.pumpWidget(ChatUnreadScope(
          unread: inbox.unreadTotal,
          child: MaterialApp(
              theme: theme(),
              home: NotificationsScreen(
                  controller: h.notices, chatController: inbox))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tin nhắn'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn Cirvia'), findsOneWidget);
      expect(inbox.unreadTotal.value, 7);
      expect(Theme.of(tester.element(find.text('Tin nhắn'))).brightness,
          brightness);
      await tester.tap(find.text('Tất cả'));
      await tester.pumpAndSettle();
      expect(inbox.unreadTotal.value, 7);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      inbox.dispose();
      h.dispose();
    });
  }
}
