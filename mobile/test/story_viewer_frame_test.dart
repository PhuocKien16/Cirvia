import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/stories/presentation/widgets/story_viewer_frame.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/widgets/profile_avatar.dart';
import 'package:cirvia_mobile/shared/widgets/unicode_emoji_picker.dart';

const inputKey = ValueKey('story-reply-input'),
    sendKey = ValueKey('story-reply-send'),
    emojiKey = ValueKey('story-reply-emoji'),
    mediaKey = ValueKey('test-only-media');

Widget frame(
        {required TextEditingController text,
        bool dark = false,
        bool available = true,
        bool canReply = true,
        Object identity = 1,
        Future<bool> Function(String)? reply,
        VoidCallback? close,
        VoidCallback? previous,
        VoidCallback? next,
        VoidCallback? replied,
        ValueChanged<bool>? pause,
        double scale = 1}) =>
    MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: StoryViewerFrame(
            identity: identity,
            displayName: 'Story của bạn bè',
            ageLabel: '2 giờ trước',
            media: const ColoredBox(key: mediaKey, color: Colors.teal),
            progress: const [.6, 0],
            available: available,
            canReply: canReply,
            replyController: text,
            onReply: reply,
            onDismiss: close ?? () {},
            onPrevious: previous,
            onNext: next,
            onReplied: replied,
            onPauseChanged: pause));

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 393.0]) {
      testWidgets('viewer footer and keyboard fit $width dark=$dark at 200%',
          (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
        });
        final text = TextEditingController();
        await tester.pumpWidget(
            frame(text: text, dark: dark, scale: 2, reply: (_) async => true));
        await tester.pumpAndSettle();
        expect(find.text('Trả lời tin...'), findsOneWidget);
        expect(find.byType(ProfileAvatar), findsOneWidget);
        final input = find.byKey(inputKey),
            emoji = find.byKey(emojiKey),
            send = find.byKey(sendKey);
        expect(find.descendant(of: input, matching: emoji), findsOneWidget);
        expect(find.descendant(of: input, matching: send), findsNothing);
        expect(tester.getRect(emoji).right,
            lessThanOrEqualTo(tester.getRect(input).right));
        expect(tester.getRect(send).left,
            greaterThan(tester.getRect(input).right));
        expect(tester.widget<IconButton>(send).onPressed, isNull);
        await tester.enterText(input, 'Trả lời nhiều dòng\nTiếng Việt 👩🏽‍💻');
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pump();
        expect(tester.widget<IconButton>(send).onPressed, isNotNull);
        expect(tester.getRect(send).bottom, lessThanOrEqualTo(720));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        text.dispose();
      });
    }
  }
  testWidgets(
      'navigation, hold pause, swipe and close delegate to supplied actions',
      (tester) async {
    final text = TextEditingController(), pauses = <bool>[];
    var previous = 0, next = 0, closed = 0;
    await tester.pumpWidget(frame(
        text: text,
        reply: (_) async => true,
        previous: () => previous++,
        next: () => next++,
        close: () => closed++,
        pause: pauses.add));
    final media = find.byKey(const ValueKey('story-media-gestures'));
    final rect = tester.getRect(media);
    await tester.tapAt(Offset(rect.left + 12, rect.center.dy));
    await tester.tapAt(Offset(rect.right - 12, rect.center.dy));
    expect(previous, 1);
    expect(next, 1);
    final hold = await tester.startGesture(rect.center);
    await tester.pump(const Duration(milliseconds: 600));
    expect(pauses.last, isTrue);
    await hold.up();
    await tester.pump();
    expect(pauses.last, isFalse);
    await tester.fling(media, const Offset(0, 240), 1000);
    await tester.pumpAndSettle();
    expect(closed, 1);
    await tester.tap(find.byTooltip('Đóng tin'));
    expect(closed, 2);
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
  testWidgets(
      'emoji preserves selection, reply is explicit and duplicate submit is locked',
      (tester) async {
    final text = TextEditingController(), pauses = <bool>[], sent = <String>[];
    var gate = Completer<bool>();
    await tester.pumpWidget(frame(
        text: text,
        pause: pauses.add,
        reply: (body) {
          sent.add(body);
          return gate.future;
        }));
    await tester.enterText(find.byKey(inputKey), 'Xin chào');
    text.selection = const TextSelection(baseOffset: 4, extentOffset: 8);
    await tester.tap(find.byKey(emojiKey));
    await tester.pumpAndSettle();
    expect(find.byType(UnicodeEmojiPicker), findsOneWidget);
    await tester.tap(find.text('👩🏽‍💻'));
    await tester.pump();
    expect(text.text, 'Xin 👩🏽‍💻');
    expect(sent, isEmpty);
    expect(pauses.last, isTrue);
    final submit = tester.widget<IconButton>(find.byKey(sendKey)).onPressed!;
    submit();
    submit();
    await tester.pump();
    expect(sent, ['Xin 👩🏽‍💻']);
    gate.complete(false);
    await tester.pumpAndSettle();
    expect(text.text, 'Xin 👩🏽‍💻');
    expect(find.textContaining('Chưa gửi được'), findsOneWidget);
    gate = Completer<bool>();
    await tester.tap(find.byKey(sendKey));
    await tester.pump();
    gate.complete(true);
    await tester.pumpAndSettle();
    expect(text.text, isEmpty);
    expect(sent.length, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
  testWidgets(
      'unavailable input removes author, media, progress and reply immediately',
      (tester) async {
    final text = TextEditingController();
    await tester.pumpWidget(
        frame(text: text, available: true, reply: (_) async => true));
    expect(find.byKey(mediaKey), findsOneWidget);
    await tester.pumpWidget(
        frame(text: text, available: false, reply: (_) async => true));
    await tester.pumpAndSettle();
    expect(find.byKey(mediaKey), findsNothing);
    expect(find.byType(ProfileAvatar), findsNothing);
    expect(find.text('Story của bạn bè'), findsNothing);
    expect(find.byKey(inputKey), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('Tin đã hết hạn hoặc không còn khả dụng'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
  testWidgets(
      'late reply after unavailable or Story identity change cannot clear a new draft',
      (tester) async {
    final text = TextEditingController();
    final gate = Completer<bool>();
    var replied = 0;
    await tester.pumpWidget(
        frame(text: text, reply: (_) => gate.future, replied: () => replied++));
    await tester.enterText(find.byKey(inputKey), 'Nội dung ban đầu');
    await tester.tap(find.byKey(sendKey));
    await tester.pump();
    text.text = 'Bản nháp mới';
    await tester.pumpWidget(frame(
        text: text,
        identity: 2,
        available: false,
        reply: (_) async => true,
        replied: () => replied++));
    gate.complete(true);
    await tester.pumpAndSettle();
    expect(text.text, 'Bản nháp mới');
    expect(replied, 0);
    expect(find.byKey(mediaKey), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
  testWidgets(
      'own Story has no reply footer and an unconnected callback never pretends to send',
      (tester) async {
    final text = TextEditingController();
    await tester.pumpWidget(frame(text: text, canReply: false));
    expect(find.byKey(inputKey), findsNothing);
    await tester.pumpWidget(frame(text: text));
    expect(tester.widget<TextField>(find.byKey(inputKey)).enabled, isFalse);
    expect(tester.widget<IconButton>(find.byKey(sendKey)).onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
}
