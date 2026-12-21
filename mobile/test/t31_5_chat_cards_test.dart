import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_share_repository.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_media_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_media_tile.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/shared_post_card.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'support/chat_fixture.dart';
import 'chat_media_test.dart' show MediaFixture, attachment;

ChatMessage message(ChatMessageType type, {ChatAttachment? media}) =>
    ChatMessage(
        id: 1,
        conversationId: 10,
        sequence: 1,
        senderId: 1,
        clientMessageId: 'one',
        type: type,
        attachment: media,
        body: type == ChatMessageType.text ? 'Text' : null,
        createdAt: chatEpoch,
        readByRecipient: true);

void main() {
  for (final type in ChatMessageType.values) {
    for (final mine in [false, true]) {
      testWidgets(
          '$type mine=$mine: only text has a bubble and metadata stays outside',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
                body: ChatMessageBubble(
                    message: message(type),
                    mine: mine,
                    read: true,
                    media: type == ChatMessageType.text
                        ? null
                        : const SizedBox(
                            key: ValueKey('media-card'),
                            width: 250,
                            height: 150)))));
        final bubble = find.byKey(const ValueKey('chat-text-bubble'));
        expect(bubble,
            type == ChatMessageType.text ? findsOneWidget : findsNothing);
        final metadata = find.byKey(const ValueKey('chat-message-metadata'));
        final content = type == ChatMessageType.text
            ? bubble
            : find.byKey(const ValueKey('media-card'));
        expect(tester.getTopLeft(metadata).dy,
            greaterThan(tester.getBottomLeft(content).dy));
        if (type == ChatMessageType.text) {
          expect(
              (tester.widget<Container>(bubble).decoration as BoxDecoration)
                  .color,
              mine
                  ? CommunityTheme.primaryColor
                  : CommunityTheme.receivedMessageColor);
        } else {
          final frames = tester.widgetList<Container>(
              find.ancestor(of: content, matching: find.byType(Container)));
          expect(
              frames.where((w) =>
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color ==
                      CommunityTheme.primaryColor),
              isEmpty);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'unavailable shared card never renders supplied stale private metadata',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
            body: SharedPostCard(
                preview: SharedPostPreview(1, 80, false, 'PRIVATE AUTHOR',
                    'PRIVATE TEXT', '/private.jpg')))));
    expect(find.text('Bài viết không còn khả dụng'), findsOneWidget);
    expect(find.textContaining('PRIVATE'), findsNothing);
    expect(find.byType(Image), findsNothing);
    final material = tester.widgetList<Material>(find.byType(Material)).last;
    expect((material.shape as RoundedRectangleBorder).side.width, 1);
  });

  testWidgets('video uses honest neutral placeholder and actual duration',
      (tester) async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final chat = ChatConversationController(10, inbox);
    var downloads = 0;
    final repo = MediaFixture()
      ..download = () async {
        downloads++;
        return Uint8List(0);
      };
    final media = ChatMediaController(chat, repo);
    const video = ChatAttachment(
        id: 9,
        type: ChatMessageType.video,
        mimeType: 'video/mp4',
        contentPath: '/private',
        sizeBytes: 20,
        width: 1920,
        height: 1080,
        durationMs: 65000);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: ChatMediaTile(
                message: message(ChatMessageType.video, media: video),
                controller: media))));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('chat-video-placeholder')), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.text('1:05'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(downloads, 0);
    await tester.pumpWidget(const SizedBox());
    media.dispose();
    chat.dispose();
    inbox.dispose();
  });

  testWidgets(
      'authorized image future survives rebuild and provides retry on failure',
      (tester) async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final chat = ChatConversationController(10, inbox);
    final gate = Completer<Uint8List>();
    var calls = 0;
    final repo = MediaFixture()
      ..download = () {
        calls++;
        return gate.future;
      };
    final media = ChatMediaController(chat, repo);
    Widget app({bool dark = false}) => MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: Scaffold(
            body: ChatMediaTile(
                message: message(ChatMessageType.image, media: attachment),
                controller: media)));
    await tester.pumpWidget(app());
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(app(dark: true));
    // Advance the standard MaterialApp theme transition without waiting for
    // the intentionally pending image's progress animation to settle.
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    expect(Theme.of(tester.element(find.byType(ChatMediaTile))).brightness,
        Brightness.dark);
    gate.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Ảnh không khả dụng · Thử lại'), findsOneWidget);
    repo.download = () async {
      calls++;
      throw Exception('offline');
    };
    await tester.tap(find.text('Ảnh không khả dụng · Thử lại'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox());
    media.dispose();
    chat.dispose();
    inbox.dispose();
  });
}
