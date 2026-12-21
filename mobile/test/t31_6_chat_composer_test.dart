import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/core/network/api_exception.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_media_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_emoji_picker.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'chat_media_test.dart' show MediaFixture;
import 'support/chat_fixture.dart';

const composerKey = ValueKey('chat-composer'),
    attachmentKey = ValueKey('chat-attachment'),
    micKey = ValueKey('chat-microphone'),
    inputKey = ValueKey('chat-message-input'),
    emojiKey = ValueKey('chat-emoji'),
    sendKey = ValueKey('chat-send');

class ComposerHarness {
  final ChatFixture repo;
  late final ChatInboxController inbox;
  late final ChatConversationController chat;
  late final ChatMediaController? media;
  ComposerHarness({ChatFixture? repository, bool withMedia = true})
      : repo = repository ?? ChatFixture() {
    inbox = ChatInboxController(repo)..bindSession(1);
    chat = ChatConversationController(10, inbox);
    media = withMedia ? ChatMediaController(chat, MediaFixture()) : null;
  }
  Widget app({bool dark = false, double scale = 1}) => MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: ChatConversationScreen(controller: chat, mediaController: media));
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    inbox.dispose();
  }
}

IconButton sendButton(WidgetTester tester) =>
    tester.widget<IconButton>(find.byKey(sendKey));

void main() {
  for (final width in [320.0, 360.0, 393.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'composer order and keyboard fit $width dark=$dark scale=$scale',
            (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.view.resetViewInsets();
          });
          final h = ComposerHarness();
          await tester.pumpWidget(h.app(dark: dark, scale: scale));
          await tester.pumpAndSettle();
          final attachment = find.byKey(attachmentKey),
              mic = find.byKey(micKey),
              input = find.byKey(inputKey),
              emoji = find.byKey(emojiKey),
              send = find.byKey(sendKey);
          void checkOrder() {
            expect(tester.getRect(attachment).right,
                lessThanOrEqualTo(tester.getRect(mic).left));
            expect(tester.getRect(mic).right,
                lessThanOrEqualTo(tester.getRect(input).left));
            expect(tester.getRect(emoji).left,
                greaterThanOrEqualTo(tester.getRect(input).left));
            expect(tester.getRect(emoji).right,
                lessThanOrEqualTo(tester.getRect(input).right));
            expect(tester.getRect(send).left,
                greaterThan(tester.getRect(input).right));
            expect(find.descendant(of: input, matching: emoji), findsOneWidget);
            expect(find.descendant(of: input, matching: send), findsNothing);
            for (final action in [attachment, mic, emoji, send]) {
              expect(tester.getSize(action).width, greaterThanOrEqualTo(44));
              expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
            }
            final edit =
                find.descendant(of: input, matching: find.byType(EditableText));
            expect(tester.getRect(edit).right,
                lessThanOrEqualTo(tester.getRect(emoji).left + 1));
          }

          checkOrder();
          expect(sendButton(tester).onPressed, isNull);
          expect(tester.widget<IconButton>(mic).onPressed, isNull);
          await tester.enterText(input, 'Nội dung dài\nDòng tiếp theo 👩🏽‍💻');
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pump();
          checkOrder();
          expect(sendButton(tester).onPressed, isNotNull);
          expect(sendButton(tester).style!.backgroundColor!.resolve({}),
              CommunityTheme.brandBlue);
          expect(tester.getRect(send).bottom, lessThanOrEqualTo(620));
          expect(tester.takeException(), isNull);
          await h.close(tester);
        });
      }
    }
  }

  testWidgets(
      'blank, Unicode limits and valid input update Send without a server call',
      (tester) async {
    final h = ComposerHarness();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final input = find.byKey(inputKey);
    for (final text in ['', '   \n\t', 'a' * 2001]) {
      await tester.enterText(input, text);
      await tester.pump();
      expect(sendButton(tester).onPressed, isNull);
      expect(find.byKey(micKey), findsOneWidget);
    }
    await tester.enterText(input, '😀' * 2000);
    await tester.pump();
    expect(sendButton(tester).onPressed, isNotNull);
    expect(h.repo.keys, isEmpty);
    await h.close(tester);
  });

  testWidgets(
      'suffix emoji replaces selection, toggles keyboard and keeps the draft across theme changes',
      (tester) async {
    final h = ComposerHarness();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final input = find.byKey(inputKey);
    await tester.enterText(input, 'Xin chào');
    final text = tester.widget<TextField>(input).controller!;
    text.selection = const TextSelection(baseOffset: 4, extentOffset: 8);
    await tester.tap(find.byKey(emojiKey));
    await tester.pumpAndSettle();
    expect(find.byType(ChatEmojiPicker), findsOneWidget);
    await tester.tap(find.text('👩🏽‍💻'));
    await tester.pump();
    expect(text.text, 'Xin 👩🏽‍💻');
    expect(text.selection.isCollapsed, isTrue);
    expect(h.repo.keys, isEmpty);
    await tester.pumpWidget(h.app(dark: true));
    await tester.pumpAndSettle();
    expect(text.text, 'Xin 👩🏽‍💻');
    expect(find.byType(ChatEmojiPicker), findsOneWidget);
    await tester.tap(find.byTooltip('Mở bàn phím'));
    await tester.pump();
    expect(find.byType(ChatEmojiPicker), findsNothing);
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    expect(find.byKey(micKey), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close(tester);
  });

  testWidgets(
      'duplicate taps issue one text send and retain a newly typed draft while sending',
      (tester) async {
    final gate = Completer<ChatMessage>();
    final h = ComposerHarness(
        repository: ChatFixture()..sending = (_, __) => gate.future);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final input = find.byKey(inputKey);
    await tester.enterText(input, 'Tin thứ nhất');
    await tester.pump();
    final submit = sendButton(tester).onPressed!;
    submit();
    submit();
    await tester.pump();
    expect(h.repo.keys.length, 1);
    expect(sendButton(tester).onPressed, isNull);
    expect(
        find.descendant(
            of: find.byKey(sendKey),
            matching: find.byType(CircularProgressIndicator)),
        findsOneWidget);
    await tester.enterText(input, 'Bản nháp tiếp theo');
    await tester.pump();
    expect(sendButton(tester).onPressed, isNull);
    gate.complete(chatMessage(2,
        clientId: h.repo.keys.single, sender: 1, body: 'Tin thứ nhất'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(input).controller!.text, 'Bản nháp tiếp theo');
    expect(sendButton(tester).onPressed, isNotNull);
    expect(h.repo.keys.length, 1);
    await h.close(tester);
  });

  testWidgets(
      'failed send keeps the original in retry state and does not replace the next draft',
      (tester) async {
    final gate = Completer<ChatMessage>();
    final h = ComposerHarness(
        repository: ChatFixture()..sending = (_, __) => gate.future);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final input = find.byKey(inputKey);
    await tester.enterText(input, 'Nội dung đang gửi');
    await tester.pump();
    await tester.tap(find.byKey(sendKey));
    await tester.pump();
    await tester.enterText(input, 'Nội dung chưa gửi');
    await tester.pump();
    gate.completeError(ApiException('Offline', code: 'NETWORK_TIMEOUT'));
    await tester.pumpAndSettle();
    expect(h.chat.pending.single.body, 'Nội dung đang gửi');
    expect(h.chat.pending.single.error, isNotNull);
    expect(
        tester.widget<TextField>(input).controller!.text, 'Nội dung chưa gửi');
    expect(find.text('Gửi thất bại · Thử lại'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close(tester);
  });

  testWidgets(
      'image/video menu stays left and media can still be sent without a caption',
      (tester) async {
    final h = ComposerHarness();
    h.media!.drafts.add(ChatMediaDraft(File('test-selection-only.mp4'),
        ChatMessageType.video, 'video/mp4', 16));
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(sendButton(tester).onPressed, isNotNull);
    await tester.tap(find.byTooltip('Đính kèm ảnh/video'));
    await tester.pumpAndSettle();
    expect(find.text('Ảnh · JPG/PNG/WebP, tối đa 5 MiB'), findsOneWidget);
    expect(find.text('Video · MP4, tối đa 50 MiB / 120 giây'), findsOneWidget);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    h.media!.cancel(h.media!.drafts.single);
    await tester.pumpAndSettle();
    expect(sendButton(tester).onPressed, isNull);
    expect(h.repo.keys, isEmpty);
    await h.close(tester);
  });

  testWidgets(
      'revoked send permission disables text, suffix and attachment without hiding controls',
      (tester) async {
    final h = ComposerHarness();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(inputKey), 'Bản nháp');
    h.inbox.accept(chatConversation(canSend: false));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(inputKey)).enabled, isFalse);
    expect(tester.widget<IconButton>(find.byKey(emojiKey)).onPressed, isNull);
    expect(sendButton(tester).onPressed, isNull);
    expect(
        tester
            .widget<PopupMenuButton<bool>>(find.descendant(
                of: find.byKey(attachmentKey),
                matching: find.byType(PopupMenuButton<bool>)))
            .enabled,
        isFalse);
    expect(find.byKey(micKey), findsOneWidget);
    expect(h.repo.keys, isEmpty);
    await h.close(tester);
  });

  testWidgets(
      'missing media integration keeps attachment and unavailable microphone visible without fake actions',
      (tester) async {
    final h = ComposerHarness(withMedia: false);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(
        tester.widget<IconButton>(find.byKey(attachmentKey)).onPressed, isNull);
    expect(tester.widget<IconButton>(find.byKey(micKey)).onPressed, isNull);
    await tester.enterText(find.byKey(inputKey), 'Vẫn gửi văn bản');
    await tester.pump();
    expect(find.byKey(micKey), findsOneWidget);
    expect(sendButton(tester).onPressed, isNotNull);
    expect(h.repo.keys, isEmpty);
    await h.close(tester);
  });
}
