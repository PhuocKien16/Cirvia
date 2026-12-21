import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/data/repositories/post_api_repository.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/saved_posts_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_interaction_bar.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_media_carousel.dart';
import 'package:cirvia_mobile/features/posts/presentation/screens/post_detail_screen.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'comment_controller_test.dart' show FakeCommentRepository;
import 'saved_posts_test.dart' show SavedFixture;
import 'user_blocking_test.dart' show unauthenticatedTestController;
import 'support/community_test_font.dart';

// Synthetic inputs are confined to tests; production still uses the authenticated repositories.
PostModel item({String visibility = 'PUBLISHED', int id = 21, String? image}) =>
    PostModel(
      id: id,
      authorId: 4,
      authorDisplayName: 'Tác giả thử',
      authorEmail: '',
      text: 'Nội dung riêng của chủ bài',
      imageUrl: image,
      likeCount: 2,
      commentCount: 3,
      isLiked: false,
      isSaved: true,
      canSave: visibility == 'PUBLISHED',
      visibility: visibility,
    );

class AccessFixture extends FakePostRepository {
  ApiException? detailFailure, feedFailure, likeFailure;
  Completer<List<PostModel>>? feedRead;
  Completer<PostModel>? detailRead;
  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) async {
    if (feedFailure != null) throw feedFailure!;
    return feedRead?.future ?? super.getFeed(page: page, size: size);
  }

  @override
  Future<PostModel> getPostById(int id) async {
    if (detailFailure != null) throw detailFailure!;
    return detailRead?.future ?? super.getPostById(id);
  }

  @override
  Future<void> likePost(int id) async {
    if (likeFailure != null) throw likeFailure!;
    return super.likePost(id);
  }
}

void main() {
  setUpAll(loadCommunityTestFont);

  for (final code in [401, 403, 404]) {
    test('detail $code evicts the feed row and saved state', () async {
      final repo = AccessFixture()..posts = [item()];
      final saved = SavedPostsController(SavedFixture());
      final controller = PostController(repo, savedPosts: saved);
      addTearDown(() {
        controller.dispose();
        saved.dispose();
      });
      await controller.loadFeed();
      expect(saved.stateFor(item()).isSaved, isTrue);
      repo.detailFailure =
          ApiException('Không còn khả dụng.', statusCode: code);
      await expectLater(
          controller.getPostDetail(21), throwsA(isA<ApiException>()));
      expect(controller.posts, isEmpty);
      expect(saved.stateFor(item()).canSave, isFalse);
    });

    test('feed $code clears cached content and can retry from server',
        () async {
      final repo = AccessFixture()..posts = [item()];
      final controller = PostController(repo);
      addTearDown(controller.dispose);
      await controller.loadFeed();
      repo.feedFailure =
          ApiException('Không còn quyền truy cập.', statusCode: code);
      await controller.loadFeed(refresh: true);
      expect(controller.posts, isEmpty);
      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNotNull);
      repo.feedFailure = null;
      await controller.loadFeed(refresh: true);
      expect(controller.posts.single.id, 21);
    });
  }

  test('a feed read predating a detail denial cannot restore the old row',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    repo.feedRead = Completer<List<PostModel>>();
    final pending = controller.loadFeed(refresh: true);
    repo.detailFailure = ApiException('Đã bị ẩn.', statusCode: 404);
    await expectLater(
        controller.getPostDetail(21), throwsA(isA<ApiException>()));
    repo.feedRead!.complete([item()]);
    await pending;
    expect(controller.posts, isEmpty);
    expect(controller.isLoading, isFalse);
  });

  test('an older successful detail cannot override a newer access denial',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    final stale = Completer<PostModel>(), latest = Completer<PostModel>();
    repo.detailRead = stale;
    final oldRead = controller.getPostDetail(21);
    repo.detailRead = latest;
    final newRead = controller.getPostDetail(21);
    final denied = expectLater(newRead, throwsA(isA<ApiException>()));
    latest.completeError(ApiException('Đã bị ẩn.', statusCode: 404));
    await denied;
    stale.complete(item());
    expect(await oldRead, isNull);
    expect(controller.posts, isEmpty);
    expect(controller.errorMessage, 'Đã bị ẩn.');
  });

  test('an older denial cannot replace a newer authorized detail', () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    final stale = Completer<PostModel>(), latest = Completer<PostModel>();
    repo.detailRead = stale;
    final oldRead = controller.getPostDetail(21);
    repo.detailRead = latest;
    final newRead = controller.getPostDetail(21);
    latest.complete(item());
    expect(await newRead, isNotNull);
    stale.completeError(ApiException('Lỗi cũ.', statusCode: 403));
    expect(await oldRead, isNull);
    expect(controller.posts.single.id, 21);
    expect(controller.errorMessage, isNull);
  });

  test('parallel detail reads for different posts remain independent',
      () async {
    final repo = AccessFixture();
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    final first = Completer<PostModel>(), second = Completer<PostModel>();
    repo.detailRead = first;
    final a = controller.getPostDetail(21);
    repo.detailRead = second;
    final b = controller.getPostDetail(22);
    second.complete(item(id: 22));
    first.complete(item());
    expect((await a)?.id, 21);
    expect((await b)?.id, 22);
  });

  test('a refused like does not roll private content back into the feed',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    repo.likeFailure = ApiException('Đã bị ẩn.', statusCode: 404);
    expect(await controller.toggleLike(controller.posts.single), isFalse);
    expect(controller.posts, isEmpty);
  });

  test(
      'like denial invalidates an older pending detail until a fresh read succeeds',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    repo.detailRead = Completer<PostModel>();
    final pending = controller.getPostDetail(21);
    repo.likeFailure = ApiException('Đã bị ẩn.', statusCode: 404);
    await controller.toggleLike(item());
    repo.detailRead!.complete(item());
    expect(await pending, isNull);
    expect(controller.isPostUnavailable(21), isTrue);
    repo.detailRead = null;
    expect((await controller.getPostDetail(21))?.id, 21);
    expect(controller.isPostUnavailable(21), isFalse);
  });

  test('temporary server failure retains the last authorized feed state',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    repo.feedFailure = ApiException('Máy chủ tạm thời lỗi.', statusCode: 500);
    await controller.loadFeed(refresh: true);
    expect(controller.posts.single.id, 21);
    repo.detailFailure =
        ApiException('Không thể kết nối.', code: 'NETWORK_ERROR');
    await expectLater(
        controller.getPostDetail(21), throwsA(isA<ApiException>()));
    expect(controller.posts.single.id, 21);
  });

  test('late denial from a previous account cannot evict the next account feed',
      () async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    await controller.loadFeed();
    repo.detailRead = Completer<PostModel>();
    final oldRead = controller.getPostDetail(21);
    controller.clear();
    repo.posts = [item(id: 22)];
    await controller.loadFeed();
    repo.detailRead!.completeError(ApiException('Phiên cũ.', statusCode: 403));
    expect(await oldRead, isNull);
    expect(controller.posts.single.id, 22);
  });

  test('real API adapter maps owner HIDDEN and respects a public-detail 404',
      () async {
    final requests = <String>[];
    final client = ApiClient(client: MockClient((request) async {
      requests.add(request.url.path);
      if (request.url.path.endsWith('/posts/me')) {
        return http.Response(
            jsonEncode({
              'content': [
                {
                  'id': 21,
                  'authorId': 4,
                  'text': 'Nội dung của tôi',
                  'visibility': 'HIDDEN'
                }
              ],
              'number': 0,
              'totalPages': 1,
              'totalElements': 1,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('{"code":"NOT_FOUND","message":"Unavailable"}', 404);
    }))
      ..setAuthToken('test-only-session');
    final repository = PostApiRepository(client);
    final own = await repository.getMyPostsPaginated();
    expect(own.items.single.isHidden, isTrue);
    await expectLater(
        repository.getPostById(21),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404)));
    expect(requests, ['/api/v1/posts/me', '/api/v1/posts/21']);
  });

  Future<void> card(WidgetTester tester, PostModel post,
      {int? viewer = 4, VoidCallback? tap, double scale = 1}) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: SingleChildScrollView(
          child: PostCardWidget(
        post: post,
        currentUserId: viewer,
        onLikeTap: () {},
        onCommentTap: () {},
        onPostTap: tap,
      )),
    ))));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'owner hidden card explains visibility without edit, share or appeal controls',
      (tester) async {
    var taps = 0;
    await card(tester, item(visibility: 'HIDDEN'), tap: () => taps++);
    expect(find.text('Đã ẩn'), findsOneWidget);
    expect(find.textContaining('không hiển thị công khai'), findsOneWidget);
    expect(find.textContaining('chưa thể chỉnh sửa'), findsOneWidget);
    expect(find.byType(PostInteractionBar), findsNothing);
    await tester.tap(find.text('Nội dung riêng của chủ bài'));
    await tester.pump();
    expect(taps, 0);
    await tester.tap(find.byTooltip('Tùy chọn bài viết'));
    await tester.pumpAndSettle();
    expect(find.text('Chỉnh sửa bài viết'), findsNothing);
    expect(find.text('Xóa bài viết'), findsNothing);
    expect(find.text('Khiếu nại'), findsNothing);
  });

  testWidgets(
      'a detail closes cached content and discussion after a refused like',
      (tester) async {
    final repo = AccessFixture()..posts = [item()];
    final controller = PostController(repo);
    final comments = CommentController(FakeCommentRepository());
    final auth = unauthenticatedTestController();
    addTearDown(() {
      controller.dispose();
      comments.dispose();
      auth.dispose();
    });
    await controller.loadFeed();
    await tester.pumpWidget(MaterialApp(
        home: PostDetailScreen(
      post: item(),
      authController: auth,
      postController: controller,
      commentController: comments,
    )));
    await tester.pumpAndSettle();
    repo.likeFailure = ApiException('Đã bị ẩn.', statusCode: 404);
    await tester.ensureVisible(find.byKey(const ValueKey('like-21')));
    await tester.tap(find.byKey(const ValueKey('like-21')));
    await tester.pumpAndSettle();
    expect(find.byType(PostCardWidget), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('bạn không có quyền truy cập'), findsOneWidget);
  });

  for (final viewer in <int?>[null, 9]) {
    testWidgets(
        'hidden snapshot discloses no text/author/media to viewer $viewer',
        (tester) async {
      await card(
          tester,
          item(
              visibility: 'HIDDEN',
              image: 'https://media.test.invalid/private.png'),
          viewer: viewer);
      expect(find.text('Nội dung không còn khả dụng.'), findsOneWidget);
      expect(find.text('Nội dung riêng của chủ bài'), findsNothing);
      expect(find.text('Tác giả thử'), findsNothing);
      expect(find.byType(PostMediaCarousel), findsNothing);
      expect(find.byType(PostInteractionBar), findsNothing);
    });
  }

  testWidgets(
      'published server snapshot restores normal presentation on rebuild',
      (tester) async {
    await card(tester, item(visibility: 'HIDDEN'));
    expect(find.byType(PostInteractionBar), findsNothing);
    await card(tester, item());
    expect(find.text('Đã ẩn'), findsNothing);
    expect(find.byType(PostInteractionBar), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('hidden notice wraps at 360px and text scale $scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await card(tester, item(visibility: 'HIDDEN'), scale: scale);
      expect(tester.takeException(), isNull);
    });
  }
}
