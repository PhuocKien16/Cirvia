import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/comments/presentation/widgets/inline_post_discussion.dart';
import 'package:cirvia_mobile/features/reactions/domain/reaction.dart';
import 'package:cirvia_mobile/features/reactions/domain/reactor.dart';
import 'package:cirvia_mobile/features/reactions/data/reaction_api_repository.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_controller.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_scope.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_widgets.dart';
import 'package:cirvia_mobile/features/reactions/presentation/comment_reaction_summary.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/widgets/unicode_emoji_picker.dart';
import 'd5_post_detail_test.dart' show DiscussionFixture;
import 'profile_layout_test.dart' show LayoutAuth;
import 'reaction_test.dart'
    show ReactionFixture, seed, reactorResponse, reactorPage, summary;

const target = ReactionTarget(10, 90);
const many = ReactionSummary(
    12,
    {
      ReactionType.love: 5,
      ReactionType.like: 5,
      ReactionType.care: 1,
      ReactionType.wow: 1
    },
    null);

CommentModel comment(int id, {int? parent, int author = 2}) => CommentModel(
    id: id,
    postId: 10,
    authorId: author,
    authorDisplayName: 'Shin',
    text: 'Bài viết hay quá! 😍',
    parentCommentId: parent,
    isAuthor: false,
    reactionSummary: many);

class DetailReactionFixture extends ReactionFixture {
  Completer<ReactorPage>? reading;
  int reads = 0;
  @override
  Future<ReactorPage> reactors(ReactionTarget target,
      {ReactionType? type, int page = 0, int size = 20}) {
    reads++;
    return reading?.future ??
        super.reactors(target, type: type, page: page, size: size);
  }
}

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 393.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'root/reply actions and suffix emoji fit $width scale=$scale dark=$dark',
            (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.view.resetViewInsets();
          });
          final repo = DiscussionFixture()
            ..comments = [comment(90), comment(91, parent: 90)];
          final comments = CommentController(repo), auth = LayoutAuth();
          final reactions =
              ReactionController(ReactionFixture()..current = many)
                ..bindSession(1);
          seed(reactions, target, many);
          seed(reactions, const ReactionTarget(10, 91), many);
          await comments.loadComments(10);
          await tester.pumpWidget(ReactionScope(
              controller: reactions,
              child: MaterialApp(
                  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(scale)),
                      child: child!),
                  home: Scaffold(
                      body: InlinePostDiscussion(
                          postId: 10,
                          commentCount: 2,
                          authController: auth,
                          controller: comments,
                          postContent: const SizedBox(height: 10),
                          initialLoading: false,
                          onRefresh: () async {},
                          onCommentsChanged: () async {})))));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('reply-toggle-90')));
          await tester.pumpAndSettle();
          for (final id in [90, 91]) {
            final row = find.byKey(ValueKey('comment-actions-$id'));
            await tester.ensureVisible(row);
            await tester.pumpAndSettle();
            final reaction = find.byKey(ValueKey('comment-reaction-$id'));
            final reply = find.descendant(
                of: row, matching: find.widgetWithText(TextButton, 'Trả lời'));
            final chip = find.byKey(ValueKey('comment-summary-$id'));
            final menu = find.descendant(
                of: row, matching: find.byType(PopupMenuButton<String>));
            final center = tester.getCenter(row).dy;
            for (final child in [reaction, reply, chip, menu]) {
              expect(tester.getCenter(child).dy, closeTo(center, .1));
              expect(tester.getRect(child).right,
                  lessThanOrEqualTo(tester.getRect(row).right + .1));
            }
            expect(tester.getRect(reply).right,
                lessThanOrEqualTo(tester.getRect(chip).left + .1));
            final button = tester.widget<TextButton>(find.descendant(
                of: reaction, matching: find.byType(TextButton)));
            expect(
                button.style!.backgroundColor!.resolve({}), Colors.transparent);
          }
          final field = find.byKey(const ValueKey('inline-comment-input'));
          final emoji = find.byKey(const ValueKey('inline-comment-emoji'));
          final send = find.byKey(const ValueKey('inline-comment-send'));
          expect(find.descendant(of: field, matching: emoji), findsOneWidget);
          expect(tester.getRect(emoji).right,
              lessThanOrEqualTo(tester.getRect(field).right));
          expect(tester.getRect(send).left,
              greaterThanOrEqualTo(tester.getRect(field).right));
          expect(find.byTooltip('Chọn emoji bình luận'), findsOneWidget);
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          await tester.enterText(field, 'Bình luận nhiều dòng\nTiếng Việt');
          await tester.pump();
          expect(tester.widget<IconButton>(send).onPressed, isNotNull);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          reactions.dispose();
          comments.dispose();
          auth.dispose();
        });
      }
    }
  }

  test(
      'leading types rank by real counts, enum ties; total includes types not shown',
      () {
    expect(commentReactionTypes(many).take(2),
        [ReactionType.like, ReactionType.love]);
    expect(many.totalCount, 12);
    expect(
        commentReactionTypes(
            const ReactionSummary(3, {ReactionType.sad: 3}, null)),
        [ReactionType.sad]);
    expect(commentReactionTypes(const ReactionSummary(0, {}, null)), isEmpty);
  });

  for (final value in [
    const ReactionSummary(0, {}, null),
    const ReactionSummary(3, {ReactionType.love: 3}, null),
    many
  ]) {
    testWidgets(
        'chip shows only real top 1-2 icons and total=${value.totalCount}',
        (tester) async {
      final c = ReactionController(ReactionFixture())..bindSession(1);
      seed(c, target, value);
      await tester.pumpWidget(ReactionScope(
          controller: c,
          child: MaterialApp(
              home: Scaffold(
                  body: Row(children: [
            CommentReactionSummary(target: target, initial: value)
          ])))));
      expect(find.byType(InkWell),
          value.totalCount == 0 ? findsNothing : findsOneWidget);
      if (value.totalCount > 0) {
        expect(find.text('${value.totalCount}'), findsOneWidget);
        final shown = commentReactionTypes(value).take(2).toList();
        for (final type in ReactionType.values) {
          expect(find.text(type.emoji),
              shown.contains(type) ? findsOneWidget : findsNothing);
        }
        expect(find.textContaining('cảm xúc'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }

  testWidgets(
      'compact reaction tap, long press, remove and failed mutation preserve server count',
      (tester) async {
    final repo = ReactionFixture()
      ..current = summary(ReactionType.like, otherLikes: 1);
    final c = ReactionController(repo)..bindSession(1);
    seed(c, target, repo.current);
    await tester.pumpWidget(ReactionScope(
        controller: c,
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
                body: Row(children: [
              ReactionButton(
                  target: target, initial: repo.current, compact: true),
              CommentReactionSummary(target: target, initial: repo.current)
            ])))));
    await tester.tap(find.byType(ReactionButton));
    await tester.pumpAndSettle();
    expect(c.value(target)!.myReaction, isNull);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byType(ReactionButton));
    await tester.pumpAndSettle();
    expect(c.value(target)!.myReaction, ReactionType.like);
    expect(find.text('2'), findsOneWidget);
    await tester.longPress(find.byType(ReactionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-LOVE')));
    await tester.pumpAndSettle();
    expect(c.value(target)!.myReaction, ReactionType.love);
    expect(find.text('2'), findsOneWidget);
    repo.failSet = true;
    await tester.tap(find.byType(ReactionButton));
    await tester.pumpAndSettle();
    expect(c.value(target)!.myReaction, ReactionType.love);
    expect(find.text('2'), findsOneWidget);
    expect(repo.calls, [null, ReactionType.like, ReactionType.love, null]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('sheet uses approved reactor API and real rows for each type tab',
      (tester) async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(request);
      final code = request.url.queryParameters['type'];
      final type = ReactionType.values.where((r) => r.code == code).firstOrNull;
      return http.Response(
          jsonEncode(reactorResponse(reactorPage(many, type: type))), 200);
    }))
      ..setAuthToken('test-only');
    final c = ReactionController(ReactionApiRepository(api))..bindSession(1);
    seed(c, target, many);
    await tester.pumpWidget(ReactionScope(
        controller: c,
        child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
                body: Row(children: [
              CommentReactionSummary(target: target, initial: many)
            ])))));
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(find.text('Người đã bày tỏ cảm xúc'), findsOneWidget);
    expect(find.text('Tất cả (12)'), findsOneWidget);
    expect(find.byKey(const ValueKey('reactor-100')), findsOneWidget);
    expect(requests.map((r) => r.url.path),
        ['/api/v1/posts/10/comments/90/reactions/users']);
    expect(requests.single.method, 'GET');
    await tester.tap(find.text('❤️ 5'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reactor-105')), findsOneWidget);
    expect(find.byKey(const ValueKey('reactor-100')), findsNothing);
    expect(requests.length, 2);
    expect(requests.last.url.queryParameters['type'], 'LOVE');
    expect(find.text('😢 0'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
      'sheet loading, failure/retry and true zero state use refreshed server summary',
      (tester) async {
    final repo = DetailReactionFixture()
      ..current = many
      ..reading = Completer<ReactorPage>();
    final c = ReactionController(repo)..bindSession(1);
    seed(c, target, many);
    await tester.pumpWidget(ReactionScope(
        controller: c,
        child: const MaterialApp(
            home: Scaffold(
                body: Row(children: [
          CommentReactionSummary(target: target, initial: many)
        ])))));
    await tester.tap(find.text('12'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    repo.reading!.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsOneWidget);
    repo.reading = null;
    repo.current = const ReactionSummary(0, {}, null);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả (0)'), findsOneWidget);
    expect(find.text('Chưa có cảm xúc nào.'), findsOneWidget);
    expect(find.text('Danh sách người bày tỏ cảm xúc hiện chưa khả dụng.'),
        findsNothing);
    expect(repo.reads, 2);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('denied reactor refresh removes cached counts and identities',
      (tester) async {
    var requests = 0;
    final api = ApiClient(client: MockClient((request) async {
      requests++;
      expect(request.url.path, '/api/v1/posts/10/comments/90/reactions/users');
      return http.Response('{"message":"Unavailable"}', 404);
    }))
      ..setAuthToken('test-only');
    final c = ReactionController(ReactionApiRepository(api))..bindSession(1);
    seed(c, target, many);
    await tester.pumpWidget(ReactionScope(
        controller: c,
        child: const MaterialApp(
            home: Scaffold(
                body: Row(children: [
          CommentReactionSummary(target: target, initial: many)
        ])))));
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả (12)'), findsNothing);
    expect(find.text('Nội dung không còn khả dụng để xem cảm xúc.'),
        findsOneWidget);
    expect(c.value(target, many), isNull);
    expect(requests, 1);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
      'suffix picker keeps selection/reply draft, menu permissions and sending state',
      (tester) async {
    final repo = DiscussionFixture()..comments = [comment(90, author: 1)];
    final c = CommentController(repo), auth = LayoutAuth();
    await c.loadComments(10);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
            body: InlinePostDiscussion(
                postId: 10,
                commentCount: 1,
                authController: auth,
                controller: c,
                postContent: const SizedBox(height: 10),
                initialLoading: false,
                onRefresh: () async {},
                onCommentsChanged: () async {}))));
    await tester.tap(find.byTooltip('Tùy chọn bình luận'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa bình luận'), findsOneWidget);
    expect(find.text('Báo cáo bình luận'), findsNothing);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trả lời'));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('inline-comment-input'));
    await tester.enterText(field, 'Xin chào');
    final input = tester.widget<TextField>(field).controller!;
    input.selection = const TextSelection(baseOffset: 4, extentOffset: 8);
    await tester.tap(find.byTooltip('Chọn emoji bình luận'));
    await tester.pumpAndSettle();
    expect(find.byType(UnicodeEmojiPicker), findsOneWidget);
    await tester.tap(find.text('👩🏽‍💻'));
    await tester.pump();
    expect(input.text, 'Xin 👩🏽‍💻');
    expect(repo.submissions, 0);
    repo.sending = Completer<CommentModel>();
    await tester.tap(find.byKey(const ValueKey('inline-comment-send')));
    await tester.pump();
    expect(
        tester
            .widget<IconButton>(
                find.byKey(const ValueKey('inline-comment-emoji')))
            .onPressed,
        isNull);
    expect(
        tester
            .widget<IconButton>(
                find.byKey(const ValueKey('inline-comment-send')))
            .onPressed,
        isNull);
    expect(input.text, 'Xin 👩🏽‍💻');
    repo.sending!.complete(CommentModel(
        id: 92,
        postId: 10,
        authorId: 1,
        authorDisplayName: 'Shin',
        text: input.text,
        parentCommentId: 90,
        isAuthor: false));
    await tester.pumpAndSettle();
    expect(input.text, isEmpty);
    expect(find.textContaining('Trả lời Shin'), findsNothing);
    expect(repo.submissions, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    auth.dispose();
  });
}
