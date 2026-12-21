import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/shared/widgets/emoji_editing.dart';
import 'package:cirvia_mobile/shared/widgets/unicode_emoji_picker.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/comments/presentation/widgets/inline_post_discussion.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'comment_controller_test.dart' show FakeCommentRepository;
import 'd5_post_detail_test.dart' show DiscussionFixture, comment;
import 'user_blocking_test.dart' show unauthenticatedTestController;

void main() {
  test(
      'Unicode insertion preserves cursor, Vietnamese draft, newline and composing range',
      () {
    final c = TextEditingController(text: 'Xin chào\nnhé');
    c.value = c.value.copyWith(
        selection: const TextSelection.collapsed(offset: 4),
        composing: const TextRange(start: 9, end: 12));
    EmojiEditing.insert(c, '👩🏽‍💻');
    expect(c.text, 'Xin 👩🏽‍💻chào\nnhé');
    expect(c.selection.baseOffset, 4 + '👩🏽‍💻'.length);
    expect(
        c.value.composing,
        const TextRange(
            start: 9 + '👩🏽‍💻'.length, end: 12 + '👩🏽‍💻'.length));
    c.dispose();
  });
  test('selection replacement and caret inside ZWJ never split a grapheme', () {
    final c = TextEditingController(text: 'A👩🏽‍💻B')
      ..selection = const TextSelection.collapsed(offset: 3);
    EmojiEditing.insert(c, '❤️');
    expect(c.text, 'A👩🏽‍💻❤️B');
    c.text = 'A👩🏽‍💻B';
    c.selection = const TextSelection(baseOffset: 2, extentOffset: 4);
    EmojiEditing.insert(c, '🥰');
    expect(c.text, 'A🥰B');
    c.dispose();
  });
  for (final emoji in ['👨‍👩‍👧‍👦', '👩🏽‍💻', '🇻🇳', '❤️', 'e\u0301']) {
    test('backspace removes the whole $emoji cluster', () {
      final c = TextEditingController(text: 'A${emoji}B')
        ..selection = TextSelection.collapsed(offset: 1 + emoji.length);
      EmojiEditing.backspace(c);
      expect(c.text, 'AB');
      expect(c.selection.baseOffset, 1);
      c.dispose();
    });
  }
  test(
      'invalid selection appends and reversed selection replaces complete clusters',
      () {
    final c = TextEditingController(text: 'Tiếng Việt');
    EmojiEditing.insert(c, '👍');
    expect(c.text, 'Tiếng Việt👍');
    c.text = 'A👨‍👩‍👧‍👦B';
    c.selection = const TextSelection(baseOffset: 6, extentOffset: 2);
    EmojiEditing.insert(c, '😆');
    expect(c.text, 'A😆B');
    c.dispose();
  });
  test(
      'existing 1000 UTF-16 comment limit remains enforced without an API write',
      () async {
    final repo = FakeCommentRepository();
    final controller = CommentController(repo);
    expect(await controller.addComment(postId: 10, text: '😀' * 501), isNull);
    expect(repo.comments, isEmpty);
    expect(controller.errorMessage, isNotNull);
    controller.dispose();
  });
  for (final width in [360.0, 430.0]) {
    testWidgets(
        'comment picker inserts at cursor, retains reply draft and submits Unicode at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });
      final repo = DiscussionFixture()..comments = [comment(1)];
      final c = CommentController(repo), auth = unauthenticatedTestController();
      await c.loadComments(10);
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
              body: InlinePostDiscussion(
                  postId: 10,
                  commentCount: 1,
                  authController: auth,
                  controller: c,
                  postContent: const SizedBox(height: 20),
                  initialLoading: false,
                  onRefresh: () async {},
                  onCommentsChanged: () async {}))));
      final field = find.byKey(const ValueKey('inline-comment-input'));
      await tester.enterText(field, 'Xin chào\nnhé');
      final input = tester.widget<TextField>(field).controller!;
      input.selection = const TextSelection.collapsed(offset: 4);
      await tester.tap(find.byTooltip('Chọn emoji bình luận'));
      await tester.pumpAndSettle();
      expect(find.byType(UnicodeEmojiPicker), findsOneWidget);
      await tester.tap(find.text('👩🏽‍💻'));
      await tester.pump();
      expect(input.text, 'Xin 👩🏽‍💻chào\nnhé');
      await tester.tap(find.text('Trả lời').first);
      await tester.pumpAndSettle();
      expect(input.text, 'Xin 👩🏽‍💻chào\nnhé');
      expect(find.textContaining('Trả lời Người bình luận'), findsOneWidget);
      await tester.tap(find.byTooltip('Chọn emoji bình luận'));
      await tester.pumpAndSettle();
      repo.failSubmit = true;
      await tester.tap(find.byKey(const ValueKey('inline-comment-send')));
      await tester.pumpAndSettle();
      expect(input.text, 'Xin 👩🏽‍💻chào\nnhé');
      expect(repo.submissions, 1);
      repo.failSubmit = false;
      await tester.tap(find.byKey(const ValueKey('inline-comment-send')));
      await tester.pumpAndSettle();
      expect(input.text, isEmpty);
      expect(repo.comments.last.text, 'Xin 👩🏽‍💻chào\nnhé');
      expect(repo.comments.last.parentCommentId, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      auth.dispose();
    });
  }
}
