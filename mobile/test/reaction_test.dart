import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/reactions/domain/reaction.dart';
import 'package:cirvia_mobile/features/reactions/domain/reactor.dart';
import 'package:cirvia_mobile/features/reactions/domain/reaction_repository.dart';
import 'package:cirvia_mobile/features/reactions/data/reaction_dto.dart';
import 'package:cirvia_mobile/features/reactions/data/reaction_api_repository.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_controller.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_scope.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_widgets.dart';
import 'package:cirvia_mobile/features/posts/data/repositories/post_api_repository.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';

const postTarget = ReactionTarget(80), commentTarget = ReactionTarget(80, 90);
ReactionSummary summary(ReactionType? mine, {int otherLikes = 0}) =>
    ReactionSummary(
        otherLikes + (mine == null ? 0 : 1),
        {
          for (final t in ReactionType.values)
            t: (t == mine ? 1 : 0) + (t == ReactionType.like ? otherLikes : 0)
        },
        mine);
Map<String, dynamic> response(ReactionSummary s) => {
      'totalCount': s.totalCount,
      'counts': {for (final t in ReactionType.values) t.code: s.counts[t] ?? 0},
      'myReaction': s.myReaction?.code,
      'likeCount': s.likeCount,
      'isLiked': s.isLiked
    };

// Reactor fixtures are test-only; production reads the approved paged API.
ReactorPage reactorPage(ReactionSummary value,
    {ReactionType? type, int page = 0, int size = 20}) {
  final all = <Reactor>[];
  var id = 100;
  for (final reaction in ReactionType.values) {
    for (var n = 0; n < (value.counts[reaction] ?? 0); n++) {
      all.add(Reactor(id, 'Person $id', null, reaction));
      id++;
    }
  }
  final filtered =
      all.where((row) => type == null || row.reactionType == type).toList();
  return ReactorPage(
      filtered.skip(page * size).take(size).toList(),
      filtered.length,
      (filtered.length + size - 1) ~/ size,
      page,
      VisibleReactionSummary(value.totalCount,
          {for (final r in ReactionType.values) r: value.counts[r] ?? 0}));
}

Map<String, dynamic> reactorResponse(ReactorPage page) => {
      'items': [
        for (final row in page.items)
          {
            'userId': row.userId,
            'displayName': row.displayName,
            'avatarUrl': row.avatarUrl,
            'reactionType': row.reactionType.code
          }
      ],
      'totalElements': page.totalElements,
      'totalPages': page.totalPages,
      'currentPage': page.currentPage,
      'visibleSummary': {
        'totalCount': page.visibleSummary.totalCount,
        'counts': {
          for (final r in ReactionType.values)
            r.code: page.visibleSummary.counts[r] ?? 0
        }
      },
    };

class ReactionFixture implements ReactionRepository {
  ReactionSummary current = summary(null);
  final calls = <ReactionType?>[];
  Completer<void>? gate;
  bool failSet = false, failRead = false;
  @override
  Future<ReactorPage> reactors(ReactionTarget target,
      {ReactionType? type, int page = 0, int size = 20}) async {
    if (failRead) throw ApiException('Timeout', code: 'NETWORK_TIMEOUT');
    return reactorPage(current, type: type, page: page, size: size);
  }

  @override
  Future<ReactionSummary> read(ReactionTarget target) async {
    if (failRead) throw ApiException('Timeout', code: 'NETWORK_TIMEOUT');
    return current;
  }

  @override
  Future<ReactionSummary> set(ReactionTarget target, ReactionType? type) async {
    calls.add(type);
    if (gate != null) await gate!.future;
    if (failSet) throw ApiException('Timeout', code: 'NETWORK_TIMEOUT');
    current = summary(type, otherLikes: 1);
    return current;
  }
}

void seed(ReactionController c, ReactionTarget target, ReactionSummary value) =>
    c.acceptRead(target, value, c.beginRead());

void main() {
  test(
      'catalog and server codec use exactly seven canonical types and strict totals',
      () {
    expect(ReactionType.values.map((t) => t.code),
        ['LIKE', 'LOVE', 'CARE', 'HAHA', 'WOW', 'SAD', 'ANGRY']);
    expect(ReactionType.care.emoji, '🥰');
    expect(
        decodeReactionSummary(response(summary(ReactionType.love))).myReaction,
        ReactionType.love);
    final invalid = response(summary(ReactionType.like))..['totalCount'] = 8;
    expect(() => decodeReactionSummary(invalid), throwsFormatException);
    final stale = response(summary(ReactionType.love))..['isLiked'] = true;
    expect(() => decodeReactionSummary(stale), throwsFormatException);
  });
  test(
      'real REST paths distinguish posts/comments and never send actor identity',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((r) async {
      requests.add(r);
      return http.Response(
          jsonEncode(response(summary(ReactionType.love))), 200);
    }))
      ..setAuthToken('test-only');
    final repo = ReactionApiRepository(api);
    await repo.set(postTarget, ReactionType.love);
    await repo.set(commentTarget, ReactionType.care);
    await repo.set(commentTarget, null);
    await repo.read(postTarget);
    expect(requests.map((r) => r.method), ['PUT', 'PUT', 'DELETE', 'GET']);
    expect(requests[0].url.path, '/api/v1/posts/80/reaction');
    expect(requests[1].url.path, '/api/v1/posts/80/comments/90/reaction');
    expect(jsonDecode(requests[0].body), {'type': 'LOVE'});
    expect(requests.last.url.path, '/api/v1/posts/80/reactions');
  });
  test(
      'single canonical state switches/removes without incrementing optimistically',
      () async {
    final repo = ReactionFixture();
    final controller = ReactionController(repo)..bindSession(1);
    seed(controller, postTarget, summary(ReactionType.like, otherLikes: 1));
    repo.gate = Completer<void>();
    final sending = controller.set(postTarget, ReactionType.love);
    expect(controller.value(postTarget)?.myReaction, ReactionType.like);
    expect(controller.busy(postTarget), true);
    expect(await controller.set(postTarget, ReactionType.care), false);
    expect(repo.calls, [ReactionType.love]);
    repo.gate!.complete();
    expect(await sending, true);
    expect(controller.value(postTarget)?.totalCount, 2);
    expect(controller.value(postTarget)?.myReaction, ReactionType.love);
    expect(await controller.set(postTarget, null), true);
    expect(controller.value(postTarget)?.totalCount, 1);
    controller.dispose();
  });
  test('stale page data cannot overwrite a newer mutation or a newer read',
      () async {
    final c = ReactionController(ReactionFixture())..bindSession(1);
    final old = c.beginRead();
    seed(c, postTarget, summary(ReactionType.like));
    await c.set(postTarget, ReactionType.love);
    c.acceptRead(postTarget, summary(ReactionType.like), old);
    expect(c.value(postTarget)?.myReaction, ReactionType.love);
    final read1 = c.beginRead(), read2 = c.beginRead();
    c.acceptRead(postTarget, summary(ReactionType.care), read2);
    c.acceptRead(postTarget, summary(ReactionType.sad), read1);
    expect(c.value(postTarget)?.myReaction, ReactionType.care);
    c.dispose();
  });
  test(
      'uncertain send reconciles committed server state and failure keeps last confirmed count',
      () async {
    final repo = ReactionFixture()
      ..failSet = true
      ..current = summary(ReactionType.love, otherLikes: 1);
    final c = ReactionController(repo)..bindSession(1);
    seed(c, postTarget, summary(null));
    expect(await c.set(postTarget, ReactionType.love), true);
    expect(c.error(postTarget), isNull);
    repo.failRead = true;
    expect(await c.set(postTarget, ReactionType.sad), false);
    expect(c.value(postTarget)?.myReaction, ReactionType.love);
    expect(c.value(postTarget)?.totalCount, 2);
    expect(c.error(postTarget), isNotNull);
    c.dispose();
  });
  test('late mutations and DTO reads cannot restore another session reaction',
      () async {
    final repo = ReactionFixture()..gate = Completer<void>();
    final c = ReactionController(repo)..bindSession(1);
    final stamp = c.beginRead(), sending = c.set(postTarget, ReactionType.love);
    c.bindSession(2);
    repo.gate!.complete();
    expect(await sending, false);
    c.acceptRead(postTarget, summary(ReactionType.love), stamp);
    expect(c.value(postTarget), isNull);
    c.dispose();
  });
  test('logout also discards an embedded summary from an old rendered model',
      () {
    final c = ReactionController(ReactionFixture())..bindSession(1);
    final initial = summary(ReactionType.love);
    expect(c.value(postTarget, initial)?.myReaction, ReactionType.love);
    c.clear();
    expect(c.value(postTarget, initial), isNull);
    c.dispose();
  });
  test('Feed repository publishes server summary without per-card HTTP reads',
      () async {
    var calls = 0;
    final c = ReactionController(ReactionFixture())..bindSession(1);
    final api = ApiClient(client: MockClient((r) async {
      calls++;
      return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 80,
                'authorId': 1,
                'authorDisplayName': 'Fixture',
                'text': 'Post',
                'likeCount': 1,
                'isLiked': false,
                'reactionSummary':
                    response(summary(ReactionType.care, otherLikes: 1))
              }
            ]
          }),
          200);
    }))
      ..setAuthToken('test-only');
    final posts = await PostApiRepository(api, reactions: c).getFeed();
    expect(posts.single.reactionSummary?.totalCount, 2);
    expect(c.value(postTarget)?.myReaction, ReactionType.care);
    expect(calls, 1);
    c.dispose();
  });
  for (final width in [360.0, 430.0]) {
    testWidgets(
        'shared reaction state, accessible long press and palette fit $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final c = ReactionController(ReactionFixture())..bindSession(1);
      seed(c, postTarget, summary(null));
      await tester.pumpWidget(ReactionScope(
          controller: c,
          child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(
                  body: Column(children: [
                ReactionButton(target: postTarget),
                ReactionSummaryView(target: postTarget),
                ReactionButton(target: postTarget),
                ReactionSummaryView(target: postTarget)
              ])))));
      await tester.longPress(find.byType(ReactionButton).first);
      await tester.pumpAndSettle();
      for (final type in ReactionType.values) {
        expect(find.byKey(ValueKey('pick-${type.code}')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('pick-CARE')));
      await tester.pumpAndSettle();
      expect(find.text('Thương thương'), findsNWidgets(2));
      expect(find.text('2 cảm xúc'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }
  testWidgets(
      'unavailable summary never renders a stale count or selected reaction',
      (tester) async {
    final c = ReactionController(ReactionFixture())..bindSession(1);
    seed(c, postTarget, summary(ReactionType.love));
    await tester.pumpWidget(ReactionScope(
        controller: c,
        child: const MaterialApp(
            home: Scaffold(body: ReactionSummaryView(target: postTarget)))));
    expect(find.text('1 cảm xúc'), findsOneWidget);
    c.acceptRead(postTarget, null, c.beginRead());
    await tester.pump();
    expect(find.text('1 cảm xúc'), findsNothing);
    expect(find.text('Cảm xúc chưa khả dụng'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'real PostCard keeps Share and four columns with reactions at $width/$scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final repo = ReactionFixture();
        final controller = ReactionController(repo)..bindSession(1);
        seed(controller, postTarget, summary(null));
        var legacyCalls = 0;
        final post = PostModel(
            id: 80,
            authorId: 1,
            authorDisplayName: 'Tác giả',
            authorEmail: '',
            text: 'Bài viết',
            likeCount: 0,
            commentCount: 0,
            isLiked: false,
            reactionSummary: summary(null));
        await tester.pumpWidget(ReactionScope(
            controller: controller,
            child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: Builder(
                    builder: (context) => MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(scale)),
                        child: Scaffold(
                            body: SingleChildScrollView(
                                child: PostCardWidget(
                                    post: post,
                                    onPostTap: null,
                                    onLikeTap: () {
                                      legacyCalls++;
                                    },
                                    onCommentTap: () {}))))))));
        await tester.tap(find.byKey(const ValueKey('like-80')));
        await tester.pumpAndSettle();
        expect(controller.value(postTarget)?.myReaction, ReactionType.like);
        expect(legacyCalls, 0);
        await tester.longPress(find.byKey(const ValueKey('like-80')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pick-CARE')));
        await tester.pumpAndSettle();
        expect(find.text('Thương thương'), findsOneWidget);
        expect(find.text('2 cảm xúc'), findsOneWidget);
        expect(find.text('Chia sẻ'), findsOneWidget);
        expect(find.text('Bình luận'), findsOneWidget);
        expect(find.text('Lưu'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      });
    }
  }
}
