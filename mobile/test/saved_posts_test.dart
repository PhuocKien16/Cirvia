import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/data/repositories/saved_post_api_repository.dart';
import 'package:cirvia_mobile/features/posts/domain/models/bookmark_state.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/posts/domain/repositories/saved_post_repository.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/saved_posts_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_interaction_bar.dart';
import 'package:cirvia_mobile/features/profile/presentation/widgets/profile_statistic_tile.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'friend_request_test.dart' show RequestsFixture;
import 'profile_layout_test.dart' show ProfileHarness, profileTestTheme;

PostModel post(int id,
        {bool saved = false,
        bool eligible = true,
        String visibility = 'PUBLISHED'}) =>
    PostModel(
        id: id,
        authorId: 2,
        authorDisplayName: 'Tác giả',
        authorEmail: '',
        text: 'Bài từ API',
        likeCount: 2,
        commentCount: 3,
        isLiked: false,
        isSaved: saved,
        canSave: eligible,
        visibility: visibility);
PaginatedResult<PostModel> page(List<PostModel> items,
        {int number = 0, int total = 1, int pages = 1}) =>
    PaginatedResult(
        items: items,
        totalElements: total,
        totalPages: pages,
        currentPage: number);

class SavedFixture implements SavedPostRepository {
  int writes = 0;
  Future<BookmarkState> Function(int, bool) write = (id, saved) async =>
      BookmarkState(postId: id, isSaved: saved, canSave: true);
  Future<BookmarkState> Function(int) read =
      (id) async => BookmarkState(postId: id, isSaved: false, canSave: true);
  Future<PaginatedResult<PostModel>> Function(int) fetch =
      (_) async => page([], total: 0, pages: 0);
  @override
  Future<BookmarkState> setSaved(int id, bool saved) {
    writes++;
    return write(id, saved);
  }

  @override
  Future<BookmarkState> readState(int id) => read(id);
  @override
  Future<PaginatedResult<PostModel>> getSaved({int page = 0, int size = 10}) =>
      fetch(page);
}

class PendingPosts extends FakePostRepository {
  final feed = Completer<List<PostModel>>();
  final detail = Completer<PostModel>();
  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) => feed.future;
  @override
  Future<PostModel> getPostById(int id) => detail.future;
}

class RefreshPosts extends FakePostRepository {
  Future<List<PostModel>> Function() read = () async => [post(1)];
  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) => read();
}

void main() {
  test(
      'Feed retains current rows during refresh and failure, replaces on success, and clears on logout',
      () async {
    final repository = RefreshPosts();
    final controller = PostController(repository);
    addTearDown(controller.dispose);
    await controller.loadFeed(refresh: true);
    final pending = Completer<List<PostModel>>();
    repository.read = () => pending.future;
    final refresh = controller.loadFeed(refresh: true);
    expect(controller.posts.single.id, 1);
    expect(controller.isLoading, isTrue);
    pending.completeError(ApiException('offline', code: 'NETWORK_UNAVAILABLE'));
    await refresh;
    expect(controller.posts.single.id, 1);
    expect(controller.errorMessage, isNotNull);
    repository.read = () async => [post(2)];
    await controller.loadFeed(refresh: true);
    expect(controller.posts.map((p) => p.id), [2]);
    controller.clear();
    expect(controller.posts, isEmpty);
  });
  test('late Feed data and Detail errors cannot return to a cleared session',
      () async {
    final repo = PendingPosts();
    final saved = SavedPostsController(SavedFixture());
    final controller = PostController(repo, savedPosts: saved);
    addTearDown(() {
      controller.dispose();
      saved.dispose();
    });
    final feed = controller.loadFeed();
    final detail = controller.getPostDetail(1);
    saved.clear();
    controller.clear();
    repo.feed.complete([post(1, saved: true)]);
    repo.detail
        .completeError(ApiException('old account error', statusCode: 404));
    await feed;
    expect(await detail, isNull);
    expect(controller.posts, isEmpty);
    expect(controller.errorMessage, isNull);
    expect(saved.stateFor(post(1)).isSaved, isFalse);
  });
  setUpAll(() async {
    final configuration = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await configuration.readAsString())['packages'] as List;
    final root = packages.singleWhere((p) => p['name'] == 'flutter')['rootUri']
        as String;
    final sdk =
        Directory.fromUri(configuration.uri.resolve(root)).parent.parent;
    final loader = FontLoader('ProfileTestRoboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      loader.addFont(Future.value(ByteData.sublistView(await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes())));
    }
    await loader.load();
  });
  test(
      'server acknowledgement only; rapid taps coalesced; stale reads before/during write ignored',
      () async {
    final repo = SavedFixture();
    final controller = SavedPostsController(repo);
    addTearDown(controller.dispose);
    final pending = Completer<BookmarkState>();
    repo.write = (_, __) => pending.future;
    final before = controller.beginRead();
    final action = controller.toggle(post(1));
    expect(controller.stateFor(post(1)).isSaved, isFalse);
    expect(controller.isBusy(1), isTrue);
    final during = controller.beginRead();
    expect(await controller.toggle(post(1)), isFalse);
    expect(repo.writes, 1);
    pending
        .complete(const BookmarkState(postId: 1, isSaved: true, canSave: true));
    expect(await action, isTrue);
    controller.reconcile([post(1)], before);
    controller.reconcile([post(1)], during);
    expect(controller.stateFor(post(1)).isSaved, isTrue);
    final fresh = controller.beginRead();
    controller.reconcile([post(1)], fresh);
    expect(controller.stateFor(post(1)).isSaved, isFalse);
  });
  test('network failure reconciles a write which committed on server',
      () async {
    final repo = SavedFixture();
    repo.write =
        (_, __) async => throw ApiException('offline', code: 'NETWORK_ERROR');
    repo.read =
        (id) async => BookmarkState(postId: id, isSaved: true, canSave: true);
    final c = SavedPostsController(repo);
    addTearDown(c.dispose);
    expect(await c.toggle(post(1)), isFalse);
    expect(c.stateFor(post(1)).isSaved, isTrue);
    expect(c.errorFor(1), isNotNull);
  });
  test('revoked access removes saved row; last unsave refreshes empty metadata',
      () async {
    final repo = SavedFixture()
      ..fetch = (_) async => page([post(1, saved: true)]);
    final c = SavedPostsController(repo);
    addTearDown(c.dispose);
    await c.refresh();
    repo.fetch = (_) async => page([], total: 0, pages: 0);
    expect(await c.toggle(post(1)), isTrue);
    expect(c.items, isEmpty);
    expect(c.totalElements, 0);
    repo.write = (_, __) async => throw ApiException('gone', statusCode: 404);
    expect(await c.toggle(post(2)), isFalse);
    expect(c.stateFor(post(2)).canSave, isFalse);
  });
  test('late mutation and list cannot cross account boundary', () async {
    final repo = SavedFixture();
    final c = SavedPostsController(repo);
    addTearDown(c.dispose);
    final write = Completer<BookmarkState>(),
        list = Completer<PaginatedResult<PostModel>>();
    repo.write = (_, __) => write.future;
    repo.fetch = (_) => list.future;
    final mutation = c.toggle(post(1));
    final loading = c.refresh();
    c.clear();
    write
        .complete(const BookmarkState(postId: 1, isSaved: true, canSave: true));
    list.complete(page([post(1, saved: true)]));
    expect(await mutation, isFalse);
    await loading;
    expect(c.items, isEmpty);
    expect(c.stateFor(post(1)).isSaved, isFalse);
    expect(c.totalElements, isNull);
  });
  test('paging retries without duplicates and newest GET wins', () async {
    final repo = SavedFixture()
      ..fetch = (number) async => page([post(number + 1, saved: true)],
          number: number, total: 2, pages: 2);
    final c = SavedPostsController(repo);
    addTearDown(c.dispose);
    await c.refresh();
    await c.loadMore();
    expect(c.items.map((p) => p.id), [1, 2]);
    expect(c.hasMore, isFalse);
    final old = c.beginRead(), newer = c.beginRead();
    c.reconcile([post(1, saved: true)], newer);
    c.reconcile([post(1)], old);
    expect(c.stateFor(post(1)).isSaved, isTrue);
    repo.fetch =
        (_) async => throw ApiException('offline', code: 'NETWORK_ERROR');
    await c.refresh();
    expect(c.error, isNotNull);
    repo.fetch = (_) async => page([], total: 0, pages: 0);
    await c.refresh();
    expect(c.error, isNull);
    expect(c.items, isEmpty);
  });
  test(
      'block hides content state and invalidates in-flight save acknowledgement',
      () async {
    final relations = FriendRequestController(RequestsFixture());
    final repo = SavedFixture();
    final c = SavedPostsController(repo, relationships: relations);
    addTearDown(() {
      c.dispose();
      relations.dispose();
    });
    final pending = Completer<BookmarkState>();
    repo.write = (_, __) => pending.future;
    final action = c.toggle(post(1));
    await relations.updateFriendship(
        2,
        () async => const RelationshipModel(
            userId: 2,
            state: RelationshipState.unavailable,
            blockedByMe: true));
    pending
        .complete(const BookmarkState(postId: 1, isSaved: true, canSave: true));
    expect(await action, isFalse);
    expect(c.isBlocked(2), isTrue);
    expect(c.stateFor(post(1)).canSave, isFalse);
    expect(await c.toggle(post(1)), isFalse);
    expect(repo.writes, 1);
  });
  test(
      'repository uses authenticated endpoints and validates acknowledgement/private projection',
      () async {
    final requests = <String>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(
          '${request.method} ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}');
      expect(request.headers['Authorization'], 'Bearer session-a');
      if (request.url.path.endsWith('/save')) {
        return http.Response(
            jsonEncode({
              'postId': 1,
              'isSaved': request.method == 'POST',
              'canSave': true
            }),
            200);
      }
      return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 1,
                'authorId': 2,
                'text': 'Real response',
                'isSaved': true,
                'canSave': true
              }
            ],
            'number': 0,
            'totalElements': 1,
            'totalPages': 1
          }),
          200);
    }))
      ..setAuthToken('session-a');
    final repo = SavedPostApiRepository(api);
    expect((await repo.setSaved(1, true)).isSaved, isTrue);
    expect((await repo.setSaved(1, false)).isSaved, isFalse);
    final result = await repo.getSaved();
    expect(result.items.single.isSaved, isTrue);
    expect(result.items.single.authorEmail, '');
    expect(requests, [
      'POST /api/v1/posts/1/save',
      'DELETE /api/v1/posts/1/save',
      'GET /api/v1/posts/saved?page=0&size=10'
    ]);
  });
  for (final width in [360.0, 430.0]) {
    testWidgets(
        'card and detail action share icon state, 48dp target, no overflow at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final c = SavedPostsController(SavedFixture());
      addTearDown(c.dispose);
      await tester.pumpWidget(MaterialApp(
          theme: profileTestTheme(),
          home: Scaffold(
              body: Column(children: [
            PostCardWidget(
                post: post(1),
                bookmarkController: c,
                onLikeTap: () {},
                onCommentTap: () {},
                onPostTap: () {}),
            Padding(
                padding: const EdgeInsets.all(16),
                child: PostInteractionBar(
                    post: post(1),
                    savedPosts: c,
                    onLike: () {},
                    onComment: () {})),
          ]))));
      expect(find.byTooltip('Lưu bài viết'), findsNWidgets(2));
      final size =
          tester.getSize(find.byKey(const ValueKey('bookmark-1')).first);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byTooltip('Lưu bài viết').first);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bỏ lưu bài viết'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Bỏ lưu bài viết').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Lưu bài viết'), findsNWidgets(2));
    });
    testWidgets(
        'private Saved tab preserves exactly two Profile statistics at $width',
        (tester) async {
      final c = SavedPostsController(SavedFixture());
      addTearDown(c.dispose);
      final h = ProfileHarness(saved: c);
      await h.mount(tester, width);
      expect(find.byType(ProfileStatisticTile), findsNWidgets(2));
      expect(find.text('Bài chưa xóa'), findsNothing);
      expect(find.text('Bài công khai'), findsNothing);
      await tester.ensureVisible(find.text('Đã lưu'));
      await tester.tap(find.text('Đã lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn chưa lưu bài viết nào'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'public profiles never expose Saved tab even with shared controller',
      (tester) async {
    final c = SavedPostsController(SavedFixture());
    addTearDown(c.dispose);
    final h = ProfileHarness(public: true, saved: c);
    await h.mount(tester, 360);
    expect(find.text('Đã lưu'), findsNothing);
    expect(c.totalElements,
        isNull); // The public screen never requests the private list.
  });
}
