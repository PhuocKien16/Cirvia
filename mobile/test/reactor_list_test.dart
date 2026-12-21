import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/reactions/data/reaction_api_repository.dart';
import 'package:cirvia_mobile/features/reactions/data/reactor_dto.dart';
import 'package:cirvia_mobile/features/reactions/domain/reaction.dart';
import 'package:cirvia_mobile/features/reactions/domain/reactor.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_controller.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_scope.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reaction_widgets.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reactor_list_controller.dart';
import 'package:cirvia_mobile/features/reactions/presentation/reactor_list_sheet.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/widgets/profile_avatar.dart';
import 'reaction_test.dart'
    show
        ReactionFixture,
        postTarget,
        commentTarget,
        seed,
        summary,
        reactorPage,
        reactorResponse;

const eight =
    ReactionSummary(8, {ReactionType.like: 5, ReactionType.love: 3}, null);

class PendingRead {
  final ReactionTarget target;
  final ReactionType? type;
  final int page, size;
  final result = Completer<ReactorPage>();
  PendingRead(this.target, this.type, this.page, this.size);
  void complete(ReactionSummary value) =>
      result.complete(reactorPage(value, type: type, page: page, size: size));
}

class PendingReactors extends ReactionFixture {
  final reads = <PendingRead>[];
  @override
  Future<ReactorPage> reactors(ReactionTarget target,
      {ReactionType? type, int page = 0, int size = 20}) {
    final read = PendingRead(target, type, page, size);
    reads.add(read);
    return read.result.future;
  }
}

class ListHarness {
  final repo = PendingReactors();
  late final ReactionController reactions;
  late final ReactorListController list;
  ListHarness({int size = 2}) {
    reactions = ReactionController(repo)..bindSession(1);
    seed(reactions, commentTarget, eight);
    list = ReactorListController(reactions, commentTarget, pageSize: size);
  }
  void dispose() {
    list.dispose();
    reactions.dispose();
  }
}

Future<void> settleReads() => Future<void>.delayed(Duration.zero);

void main() {
  test('approved Post/Comment GET paths, filter and page never send actor data',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(request);
      final query = request.url.queryParameters;
      final type =
          ReactionType.values.where((r) => r.code == query['type']).firstOrNull;
      return http.Response(
          jsonEncode(reactorResponse(reactorPage(eight,
              type: type,
              page: int.parse(query['page']!),
              size: int.parse(query['size']!)))),
          200);
    }))
      ..setAuthToken('test-only');
    final repo = ReactionApiRepository(api);
    final first = await repo.reactors(postTarget,
        type: ReactionType.like, page: 1, size: 2);
    final all = await repo.reactors(commentTarget);
    expect(first.items.map((r) => r.userId), [102, 103]);
    expect(first.totalElements, 5);
    expect(first.visibleSummary.totalCount, 8);
    expect(all.items.length, 8);
    expect(requests.map((r) => r.url.path), [
      '/api/v1/posts/80/reactions/users',
      '/api/v1/posts/80/comments/90/reactions/users'
    ]);
    expect(requests.first.url.queryParameters,
        {'page': '1', 'size': '2', 'type': 'LIKE'});
    expect(requests.last.url.queryParameters, {'page': '0', 'size': '20'});
    expect(requests.every((r) => r.method == 'GET' && r.body.isEmpty), isTrue);
    await expectLater(repo.reactors(postTarget, page: -1), throwsArgumentError);
    await expectLater(repo.reactors(postTarget, size: 51), throwsArgumentError);
    expect(requests.length, 2);
  });

  test('reactor decoder rejects invalid identities, order, totals and filters',
      () {
    final original = reactorResponse(reactorPage(eight, size: 2));
    final mutations = <void Function(Map<String, dynamic>)>[
      (j) => j['totalElements'] = 99,
      (j) => j['totalPages'] = 1,
      (j) => j['currentPage'] = 1,
      (j) => j['visibleSummary']['counts']['CARE'] = -1,
      (j) => j['visibleSummary']['counts'].remove('SAD'),
      (j) => j['items'].removeLast(),
      (j) => j['items'][0]['userId'] = 0,
      (j) => j['items'][1]['userId'] = 100,
      (j) => j['items'][0]['displayName'] = ' ',
      (j) => j['items'][0]['avatarUrl'] = 123,
      (j) => j['items'][0]['reactionType'] = 'love',
      (j) => j['items'][0]['reactionType'] = 'SAD',
    ];
    for (final mutate in mutations) {
      final invalid = jsonDecode(jsonEncode(original)) as Map<String, dynamic>;
      mutate(invalid);
      expect(() => decodeReactorPage(invalid, page: 0, size: 2),
          throwsFormatException);
    }
    final filtered =
        reactorResponse(reactorPage(eight, type: ReactionType.love, size: 2));
    filtered['items'][0]['reactionType'] = 'LIKE';
    expect(
        () => decodeReactorPage(filtered,
            page: 0, size: 2, type: ReactionType.love),
        throwsFormatException);
    original['items'][0]['avatarUrl'] = '/uploads/avatar.png';
    final decoded = decodeReactorPage(original, page: 0, size: 2);
    expect(decoded.items.first.avatarUrl, '/uploads/avatar.png');
    expect(() => decoded.items.clear(), throwsUnsupportedError);
    expect(() => decoded.visibleSummary.counts.clear(), throwsUnsupportedError);
  });

  test('rapid tab changes discard late responses and keep only current rows',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.reads[0].complete(eight);
    await initial;
    final love = h.list.select(ReactionType.love);
    final like = h.list.select(ReactionType.like);
    expect(h.list.items, isEmpty);
    expect(h.list.summary!.totalCount, 8);
    h.repo.reads[2].complete(eight);
    await like;
    h.repo.reads[1].complete(eight);
    await love;
    expect(h.list.type, ReactionType.like);
    expect(
        h.list.items.map((r) => r.reactionType).toSet(), {ReactionType.like});
    expect(h.list.totalElements, 5);
    expect(h.reactions.value(commentTarget)!.totalCount, 8);
  });

  test(
      'load more locks duplicate requests, retries same page and deduplicates IDs',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.reads[0].complete(eight);
    await initial;
    final more = h.list.loadMore();
    await h.list.loadMore();
    expect(h.repo.reads.length, 2);
    h.repo.reads[1].result.completeError(Exception('offline'));
    await more;
    expect(h.list.items.map((r) => r.userId), [100, 101]);
    expect(h.list.moreError, isNotNull);
    final retry = h.list.loadMore();
    expect(h.repo.reads.last.page, 1);
    final next = reactorPage(eight, page: 1, size: 2);
    h.repo.reads.last.result.complete(ReactorPage([
      const Reactor(101, 'Updated public name', null, ReactionType.like),
      next.items.last
    ], 8, 4, 1, next.visibleSummary));
    await retry;
    expect(h.list.items.map((r) => r.userId), [100, 101, 103]);
    expect(h.list.items[1].displayName, 'Updated public name');
    expect(h.list.moreError, isNull);
    expect(h.list.hasMore, isTrue);
  });

  test(
      'count changes between pages restart at zero instead of merging snapshots',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.reads[0].complete(eight);
    await initial;
    final more = h.list.loadMore();
    h.repo.reads[1].complete(summary(ReactionType.love, otherLikes: 3));
    await settleReads();
    expect(h.repo.reads.last.page, 0);
    expect(h.list.items, isEmpty);
    h.repo.reads.last.complete(summary(ReactionType.love, otherLikes: 3));
    await more;
    expect(h.list.totalElements, 4);
    expect(h.list.items.length, 2);
  });

  test(
      'target mutation invalidates pending rows and refreshes confirmed result',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.gate = Completer<void>();
    final mutation = h.reactions.set(commentTarget, ReactionType.love);
    expect(h.list.loading, isTrue);
    expect(h.repo.reads.length, 1);
    h.repo.reads[0].complete(eight);
    await initial;
    expect(h.list.items, isEmpty);
    h.repo.gate!.complete();
    await mutation;
    expect(h.repo.reads.length, 2);
    h.repo.reads.last.complete(h.repo.current);
    await settleReads();
    expect(h.list.summary!.totalCount, 2);
    expect(h.reactions.value(commentTarget)!.myReaction, ReactionType.love);
    // An unrelated target refresh does not replace this list.
    seed(h.reactions, postTarget, eight);
    expect(h.repo.reads.length, 2);
  });

  test(
      'selected type disappearing after removal returns to All with fresh data',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.reads[0].complete(eight);
    await initial;
    final selected = h.list.select(ReactionType.love);
    h.repo.reads[1].complete(summary(null, otherLikes: 2));
    await settleReads();
    expect(h.list.type, isNull);
    expect(h.repo.reads.last.type, isNull);
    h.repo.reads.last.complete(summary(null, otherLikes: 2));
    await selected;
    expect(h.list.summary!.counts[ReactionType.love], 0);
    expect(h.list.totalElements, 2);
  });

  for (final status in [401, 403, 404]) {
    test('$status on later page clears cached identities, counts and chip',
        () async {
      final h = ListHarness();
      addTearDown(h.dispose);
      final initial = h.list.initialize();
      h.repo.reads[0].complete(eight);
      await initial;
      final more = h.list.loadMore();
      h.repo.reads.last.result
          .completeError(ApiException('Unavailable', statusCode: status));
      await more;
      expect(h.list.items, isEmpty);
      expect(h.list.summary, isNull);
      expect(h.list.totalElements, 0);
      expect(h.list.hasMore, isFalse);
      expect(h.reactions.denied(commentTarget), isTrue);
      expect(h.reactions.value(commentTarget, eight), isNull);
      final retry = h.list.refresh();
      h.repo.reads.last.complete(summary(null, otherLikes: 1));
      await retry;
      expect(h.list.items.length, 1);
      expect(h.reactions.denied(commentTarget), isFalse);
      // Reading a visible list never changes the old aggregate contract.
      expect(h.reactions.value(commentTarget), isNull);
    });
  }

  test(
      'reactor denial invalidates aggregate reads begun before access was revoked',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final staleAggregate = h.reactions.beginRead();
    final initial = h.list.initialize();
    h.repo.reads.single.result
        .completeError(ApiException('Unavailable', statusCode: 404));
    await initial;
    h.reactions.acceptRead(commentTarget, eight, staleAggregate);
    expect(h.reactions.denied(commentTarget), isTrue);
    expect(h.reactions.value(commentTarget, eight), isNull);
    expect(h.list.items, isEmpty);
    expect(h.repo.reads.length, 1);
  });

  test(
      'denied retries survive unrelated notifications and repeat denial stays an error',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.reactions.acceptRead(commentTarget, null, h.reactions.beginRead());
    h.repo.reads[0].complete(eight);
    await initial;
    expect(h.list.items, isEmpty);
    final rejected = h.list.refresh();
    h.repo.reads.last.result
        .completeError(ApiException('Unavailable', statusCode: 404));
    await rejected;
    expect(h.list.error, contains('không còn khả dụng'));
    final retry = h.list.refresh();
    seed(h.reactions, postTarget, eight);
    h.repo.reads.last.complete(eight);
    await retry;
    expect(h.repo.reads.length, 3);
    expect(h.list.items.length, 2);
    expect(h.list.error, isNull);
    expect(h.reactions.denied(commentTarget), isFalse);
  });

  test(
      'session switch clears cached rows and discards old in-flight identities',
      () async {
    final h = ListHarness();
    addTearDown(h.dispose);
    final initial = h.list.initialize();
    h.repo.reads[0].complete(eight);
    await initial;
    final more = h.list.loadMore();
    h.reactions.bindSession(9);
    expect(h.list.items, isEmpty);
    expect(h.list.summary, isNull);
    expect(h.list.canRetry, isFalse);
    h.repo.reads.last.complete(eight);
    await more;
    await h.list.refresh();
    expect(h.repo.reads.length, 2);
    expect(h.list.items, isEmpty);
  });

  test(
      'dispose discards late responses without notification or retaining users',
      () async {
    final h = ListHarness();
    final initial = h.list.initialize();
    var notifications = 0;
    h.list.addListener(() => notifications++);
    h.list.dispose();
    h.repo.reads.single.complete(eight);
    await initial;
    expect(notifications, 0);
    expect(h.list.items, isEmpty);
    h.reactions.dispose();
  });

  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 393.0]) {
      testWidgets('Post sheet real rows and type tabs fit $width dark=$dark',
          (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final repo = ReactionFixture()..current = eight;
        final reactions = ReactionController(repo)..bindSession(1);
        seed(reactions, postTarget, eight);
        await tester.pumpWidget(ReactionScope(
            controller: reactions,
            child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!),
                home: const Scaffold(
                    body: ReactionSummaryView(
                        target: postTarget, initial: eight)))));
        await tester.tap(find.text('8 cảm xúc'));
        await tester.pumpAndSettle();
        expect(find.byType(ReactorListSheet), findsOneWidget);
        expect(find.text('Tất cả (8)'), findsOneWidget);
        expect(find.byKey(const ValueKey('reactor-100')), findsOneWidget);
        expect(find.byType(ProfileAvatar), findsWidgets);
        expect(find.byKey(const ValueKey('reactor-tab-SAD')), findsNothing);
        await tester
            .ensureVisible(find.byKey(const ValueKey('reactor-tab-LOVE')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('reactor-tab-LOVE')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('reactor-100')), findsNothing);
        expect(find.byKey(const ValueKey('reactor-105')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byType(ReactorListSheet), findsNothing);
        expect(reactions.value(postTarget)!.totalCount, 8);
        await tester.pumpWidget(const SizedBox());
        reactions.dispose();
      });
    }
  }

  testWidgets(
      'sheet pages with real server identities, resets on filter and refreshes on close',
      (tester) async {
    final repo = ReactionFixture()
      ..current = summary(ReactionType.love, otherLikes: 20);
    final reactions = ReactionController(repo)..bindSession(1);
    seed(reactions, postTarget, repo.current);
    await tester.pumpWidget(ReactionScope(
        controller: reactions,
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
                body: ReactionSummaryView(
                    target: postTarget, initial: repo.current)))));
    await tester.tap(find.text('21 cảm xúc'));
    await tester.pumpAndSettle();
    final list = find.descendant(
        of: find.byType(ListView), matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(find.text('Xem thêm'), 350,
        scrollable: list);
    await tester.tap(find.text('Xem thêm'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('reactor-120')), 200,
        scrollable: list);
    expect(find.text('Person 120'), findsOneWidget);
    expect(find.text('Xem thêm'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('reactor-tab-LOVE')));
    await tester.pumpAndSettle();
    expect(find.text('Person 120'), findsOneWidget);
    expect(find.text('Person 100'), findsNothing);
    repo.current = summary(null, otherLikes: 3);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('3 cảm xúc'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    reactions.dispose();
  });

  for (final self in [false, true]) {
    testWidgets(
        'reactor tap routes to existing ${self ? 'own' : 'public'} Profile and rechecks on return',
        (tester) async {
      final repo = ReactionFixture()..current = summary(null, otherLikes: 1);
      final reactions = ReactionController(repo)..bindSession(self ? 100 : 1);
      seed(reactions, commentTarget, repo.current);
      RouteSettings? opened;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () =>
                          showReactorList(context, reactions, commentTarget),
                      child: const Text('Open')))),
          onGenerateRoute: (settings) {
            opened = settings;
            return MaterialPageRoute(
                settings: settings,
                builder: (_) => Scaffold(
                    appBar: AppBar(), body: const Text('Profile route')));
          }));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Person 100'));
      await tester.pumpAndSettle();
      expect(opened!.name, self ? '/profile' : '/public-profile');
      expect(opened!.arguments, 100);
      expect(find.text('Profile route'), findsOneWidget);
      // Profile action can change visibility; list revalidates on return.
      repo.current = summary(null);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Person 100'), findsNothing);
      expect(find.text('Chưa có cảm xúc nào.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      reactions.dispose();
    });
  }
}
