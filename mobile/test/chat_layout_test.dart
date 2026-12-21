import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/chat_fixture.dart';
import 'chat_media_test.dart' show MediaFixture;
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_media_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_emoji_picker.dart';

void main() {
  for (final width in [360.0, 393.0, 412.0]) {
    testWidgets('media composer, queue and emoji panel fit $width width',
        (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final inbox = ChatInboxController(ChatFixture())..bindSession(1);
      final chat = ChatConversationController(10, inbox);
      final media = ChatMediaController(chat, MediaFixture())
        ..drafts.add(ChatMediaDraft(File('selection-only.mp4'),
            ChatMessageType.video, 'video/mp4', 16));
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: ChatConversationScreen(
              controller: chat, mediaController: media)));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Đính kèm ảnh/video'), findsOneWidget);
      expect(find.textContaining('Đã chọn 1 tệp'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Chọn emoji'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatEmojiPicker), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      inbox.dispose();
    });
    testWidgets('inbox and conversation fit approved $width width',
        (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final repo = ChatFixture();
      final inbox = ChatInboxController(repo)..bindSession(1);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: ChatInboxScreen(controller: inbox)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Bạn Cirvia'), findsOneWidget);
      expect(find.byKey(const ValueKey('main-nav-3')), findsOneWidget);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: ChatConversationScreen(
              controller: ChatConversationController(10, inbox))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Nhập tin nhắn...'), findsOneWidget);
      expect(find.textContaining('Xin chào'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      inbox.dispose();
    });
  }
}
