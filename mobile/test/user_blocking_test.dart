import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/blocking/data/repositories/blocking_api_repository.dart';
import 'package:cirvia_mobile/features/blocking/domain/models/blocked_user_model.dart';
import 'package:cirvia_mobile/features/blocking/domain/repositories/blocking_repository.dart';
import 'package:cirvia_mobile/features/blocking/presentation/controllers/blocking_controller.dart';
import 'package:cirvia_mobile/features/blocking/presentation/screens/blocked_users_screen.dart';
import 'package:cirvia_mobile/features/blocking/presentation/widgets/block_user_action.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/widgets/relationship_actions.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/profile/presentation/controllers/profile_controller.dart';
import 'package:cirvia_mobile/features/user_search/presentation/controllers/user_search_controller.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/screens/post_detail_screen.dart';
import 'comment_controller_test.dart' show FakeCommentRepository;
import 'friend_request_test.dart' show RequestsFixture;
import 'friends_management_test.dart' show FriendsFixture, friendsPage;
import 'profile_controller_test.dart' show Profiles, page, post;
import 'post_controller_test.dart' show FakePostRepository;
import 'user_search_test.dart' show SearchRepositoryFixture, result;

// Test-only repositories. Runtime DI uses BlockingApiRepository and server-owned relationship state.
RelationshipModel restricted({int id = 2, bool own = true}) =>
    RelationshipModel(
        userId: id, state: RelationshipState.unavailable, blockedByMe: own);
RelationshipModel unrelated({int id = 2}) =>
    RelationshipModel(userId: id, state: RelationshipState.notFriends);
PaginatedResult<BlockedUserModel> blockedPage(List<int> ids,
        {int number = 0, int pages = 1}) =>
    PaginatedResult(
        items: ids
            .map((id) => BlockedUserModel(
                userId: id,
                displayName: 'Tài khoản $id',
                blockedAt: DateTime.utc(2026, 11, 12)))
            .toList(),
        totalElements: ids.length,
        totalPages: pages,
        currentPage: number);

class BlockingFixture implements BlockingRepository {
  int blocks = 0, unblocks = 0;
  final pageCalls = <int>[];
  Future<RelationshipModel> Function(int) create =
      (id) async => restricted(id: id);
  Future<RelationshipModel> Function(int) remove =
      (id) async => unrelated(id: id);
  Future<PaginatedResult<BlockedUserModel>> Function(int) list =
      (_) async => blockedPage([]);
  @override
  Future<RelationshipModel> block(int id) {
    blocks++;
    return create(id);
  }

  @override
  Future<RelationshipModel> unblock(int id) {
    unblocks++;
    return remove(id);
  }

  @override
  Future<PaginatedResult<BlockedUserModel>> getBlocked(
      {int page = 0, int size = 20}) {
    pageCalls.add(page);
    return list(page);
  }
}

class PublicProfilesFixture extends Profiles {
  Future<PaginatedResult<PostModel>> Function(int) fetch =
      (_) async => page(0, [1], total: 1);
  @override
  Future<PaginatedResult<PostModel>> getUserPostsPaginated(int userId,
          {int page = 0, int size = 10}) =>
      fetch(page);
}

class DeniedCommentsFixture extends FakeCommentRepository {
  int? requestedParent;
  @override
  Future<CommentModel> createComment(
      {required int postId, required String text, int? parentCommentId}) async {
    requestedParent = parentCommentId;
    throw ApiException('Không thể thực hiện tương tác với tài khoản này.',
        statusCode: 403);
  }
}

class DeniedPostsFixture extends FakePostRepository {
  int likeCalls = 0, unlikeCalls = 0;
  @override
  Future<void> likePost(int id) async {
    likeCalls++;
    throw ApiException('Không thể thực hiện tương tác với tài khoản này.',
        statusCode: 403);
  }

  @override
  Future<void> unlikePost(int id) async {
    unlikeCalls++;
  }
}

AuthController unauthenticatedTestController() => AuthController(
    authRepository: AuthApiRepository(
        ApiClient(client: MockClient((_) async => http.Response('', 401)))),
    sessionManager: SessionManager());

void main() {
  BlockingController make(
      BlockingFixture repo, FriendRequestController relationships) {
    final c = BlockingController(repo, relationships);
    addTearDown(() {
      c.dispose();
      relationships.dispose();
    });
    return c;
  }

  test(
      'waits for confirmation and shares per-user mutation lock with friendship actions',
      () async {
    final gate = Completer<RelationshipModel>();
    final repo = BlockingFixture()..create = (_) => gate.future;
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(repo, relationships);
    await relationships.loadRelationship(2);
    final blocking = c.setBlocked(2, true);
    expect(
        relationships.relationshipFor(2)!.state, RelationshipState.notFriends);
    expect(await c.setBlocked(2, true), isFalse);
    expect(await relationships.send(2), isFalse);
    expect(repo.blocks, 1);
    gate.complete(restricted());
    expect(await blocking, isTrue);
    expect(relationships.relationshipFor(2)!.blockedByMe, isTrue);
    expect(c.isBusy(2), isFalse);
  });

  test(
      'failure retains confirmed relationship and logout drops late block result',
      () async {
    final repo = BlockingFixture()
      ..create =
          (_) async => throw ApiException('Không thể chặn.', statusCode: 403);
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(repo, relationships);
    await relationships.loadRelationship(2);
    expect(await c.setBlocked(2, true), isFalse);
    expect(
        relationships.relationshipFor(2)!.state, RelationshipState.notFriends);
    expect(c.errorFor(2), 'Không thể chặn.');
    final gate = Completer<RelationshipModel>();
    repo.create = (_) => gate.future;
    final pending = c.setBlocked(2, true);
    c.clear();
    relationships.clear();
    gate.complete(restricted());
    expect(await pending, isFalse);
    expect(relationships.relationshipFor(2), isNull);
    expect(c.items, isEmpty);
  });

  test(
      'unblock respects reverse restriction and never invents restored friendship',
      () async {
    final repo = BlockingFixture()
      ..remove = (_) async => restricted(own: false);
    final relationships = FriendRequestController(
        RequestsFixture()..read = (_) async => restricted());
    final c = make(repo, relationships);
    await relationships.loadRelationship(2);
    expect(await c.setBlocked(2, false), isTrue);
    expect(
        relationships.relationshipFor(2)!.state, RelationshipState.unavailable);
    expect(relationships.relationshipFor(2)!.blockedByMe, isFalse);
    repo.remove = (_) async => unrelated();
    expect(await c.setBlocked(2, false), isTrue);
    expect(
        relationships.relationshipFor(2)!.state, RelationshipState.notFriends);
  });

  test(
      'pagination deduplicates, retries correct page and ignores old session/list',
      () async {
    final repo = BlockingFixture()
      ..list =
          (p) async => blockedPage(p == 0 ? [2] : [2, 3], number: p, pages: 2);
    final c = make(repo, FriendRequestController(RequestsFixture()));
    await c.refresh();
    repo.list = (_) async => throw ApiException('Mất kết nối');
    await c.loadMore();
    expect(c.moreError, isNotNull);
    repo.list = (p) async => blockedPage([2, 3], number: p, pages: 2);
    await c.loadMore();
    expect(c.items.map((u) => u.userId), [2, 3]);
    expect(repo.pageCalls, [0, 1, 1]);
    final old = Completer<PaginatedResult<BlockedUserModel>>();
    repo.list = (_) => old.future;
    final pending = c.refresh();
    c.clear();
    old.complete(blockedPage([2]));
    await pending;
    expect(c.items, isEmpty);
    expect(c.total, isNull);
  });

  test(
      'confirmed block invalidates pending detail and refreshes real friends count',
      () async {
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(BlockingFixture(), relationships);
    final friendsRepo = FriendsFixture();
    final friends = FriendsController(friendsRepo, relationships);
    addTearDown(friends.dispose);
    await friends.refresh();
    await relationships.loadIncomingRequest(10, 4);
    expect(relationships.detail, isNotNull);
    friendsRepo.fetch = (_, __, ___) async => friendsPage([]);
    expect(await c.setBlocked(2, true), isTrue);
    expect(relationships.detail, isNull);
    expect(friends.friends, isEmpty);
    expect(friends.totalFriends, 0);
  });

  test(
      'search invalidates old pages immediately on confirmed restriction and reloads backend',
      () async {
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(BlockingFixture(), relationships);
    final repo = SearchRepositoryFixture()
      ..fetch = (_, __) async => result([2, 3]);
    final search = UserSearchController(repo, relationships: relationships);
    addTearDown(search.dispose);
    search.setQuery('Name');
    await search.refresh();
    final delayed = Completer<PaginatedResult<UserSearchModel>>();
    repo.fetch = (_, __) => delayed.future;
    final oldPage = search.refresh();
    repo.fetch = (_, __) async => result([3]);
    await c.setBlocked(2, true);
    delayed.complete(result([2, 3]));
    await oldPage;
    expect(search.users.map((u) => u.id), [3]);
    repo.fetch = (_, __) async => result([2, 3]);
    await c.setBlocked(2, false);
    expect(search.users.map((u) => u.id), [2, 3]);
  });

  test(
      'loaded profile and late profile responses are cleared by block and logout',
      () async {
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(BlockingFixture(), relationships);
    final repo = PublicProfilesFixture();
    final profile =
        ProfileController(FakePostRepository(), repo, 2, relationships);
    addTearDown(profile.dispose);
    await profile.loadProfilePosts();
    expect(profile.myPosts, isNotEmpty);
    expect(profile.publicProfile, isNotNull);
    final delayed = Completer<PaginatedResult<PostModel>>();
    repo.fetch = (_) => delayed.future;
    final pending = profile.loadProfilePosts();
    await c.setBlocked(2, true);
    delayed.complete(page(0, [9], total: 1));
    await pending;
    expect(profile.accessRestricted, isTrue);
    expect(profile.myPosts, isEmpty);
    expect(profile.publicProfile, isNull);
    await c.setBlocked(2, false);
    repo.fetch = (_) async => page(0, [1], total: 1);
    await profile.loadProfilePosts();
    expect(profile.publicProfile, isNotNull);
    relationships.clear();
    expect(profile.myPosts, isEmpty);
    expect(profile.publicProfile, isNull);
  });

  test('404 on public pagination clears previously visible profile and posts',
      () async {
    final repo = PublicProfilesFixture()
      ..fetch = (_) async => page(0, [1], total: 20);
    final c = ProfileController(FakePostRepository(), repo, 2);
    addTearDown(c.dispose);
    await c.loadProfilePosts();
    repo.fetch = (_) async =>
        throw ApiException('Không tìm thấy người dùng.', statusCode: 404);
    await c.loadMorePosts();
    expect(c.accessRestricted, isTrue);
    expect(c.myPosts, isEmpty);
    expect(c.publicProfile, isNull);
  });

  test(
      'real API contract maps JWT, block, unblock readback, public list and pagination',
      () async {
    final calls = <http.Request>[];
    final api = ApiClient(client: MockClient((r) async {
      calls.add(r);
      if (r.method == 'DELETE') return http.Response('', 204);
      if (r.url.path.endsWith('/blocked')) {
        return http.Response(
            jsonEncode({
              'content': [
                {
                  'userId': 2,
                  'displayName': 'Tài khoản 2',
                  'avatarId': null,
                  'blockedAt': '2026-11-12T00:00:00Z'
                }
              ],
              'number': 1,
              'totalElements': 1,
              'totalPages': 2,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(
          jsonEncode({
            'userId': 2,
            'state': r.method == 'POST' ? 'UNAVAILABLE' : 'NOT_FRIENDS',
            'requestId': null,
            'version': null,
            'blockedByMe': r.method == 'POST'
          }),
          200);
    }))
      ..setAuthToken('test-only-jwt');
    final repo = BlockingApiRepository(api);
    expect((await repo.block(2)).blockedByMe, isTrue);
    expect((await repo.unblock(2)).state, RelationshipState.notFriends);
    final page = await repo.getBlocked(page: 1, size: 1);
    expect(page.items.single.displayName, 'Tài khoản 2');
    expect(calls.map((r) => r.method), ['POST', 'DELETE', 'GET', 'GET']);
    expect(calls.first.url.path, endsWith('/users/2/block'));
    expect(calls[2].url.path, endsWith('/friends/relationship/2'));
    expect(calls.last.url.queryParameters, {'page': '1', 'size': '1'});
    expect(
        calls
            .every((r) => r.headers['Authorization'] == 'Bearer test-only-jwt'),
        isTrue);
  });

  test(
      'malformed block list and relationship response produce Vietnamese errors',
      () async {
    final repo = BlockingApiRepository(ApiClient(
        client:
            MockClient((_) async => http.Response('{"content":null}', 200))));
    await expectLater(repo.getBlocked(), throwsA(isA<ApiException>()));
    await expectLater(repo.block(2), throwsA(isA<ApiException>()));
  });

  test('unblock stays confirmed when the target has become unavailable',
      () async {
    final api = ApiClient(
        client: MockClient((r) async => r.method == 'DELETE'
            ? http.Response('', 204)
            : http.Response(
                '{"code":"NOT_FOUND","message":"Không tìm thấy người dùng."}',
                404,
                headers: {'content-type': 'application/json; charset=utf-8'})));
    final result = await BlockingApiRepository(api).unblock(2);
    expect(result.blockedByMe, isFalse);
    expect(result.state, RelationshipState.unavailable);
  });

  testWidgets(
      'profile block menu requires confirmation and cancel never changes state',
      (tester) async {
    final repo = BlockingFixture();
    final relationships = FriendRequestController(RequestsFixture());
    final c = make(repo, relationships);
    await relationships.loadRelationship(2);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            appBar: AppBar(actions: [
          BlockUserAction(controller: c, userId: 2, displayName: 'Tài khoản 2')
        ]))));
    await tester.tap(find.byType(BlockUserAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chặn người dùng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.blocks, 0);
    await tester.tap(find.byType(BlockUserAction));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chặn người dùng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chặn'));
    await tester.pumpAndSettle();
    expect(repo.blocks, 1);
    await tester.tap(find.byType(BlockUserAction));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ chặn'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'blocked users retries errors and confirms unblock before removing row',
      (tester) async {
    var exists = true;
    final repo = BlockingFixture()
      ..list = (_) async => throw ApiException('Không thể tải danh sách.');
    repo.remove = (_) async {
      exists = false;
      return unrelated();
    };
    final c = make(repo, FriendRequestController(RequestsFixture()));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme, home: BlockedUsersScreen(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsOneWidget);
    repo.list = (_) async => blockedPage(exists ? [2] : []);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Tài khoản 2'), findsOneWidget);
    await tester.tap(find.text('Bỏ chặn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.unblocks, 0);
    await tester.tap(find.text('Bỏ chặn'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Bỏ chặn'));
    await tester.pumpAndSettle();
    expect(repo.unblocks, 1);
    expect(find.text('Bạn chưa chặn tài khoản nào.'), findsOneWidget);
  });

  testWidgets('restricted relationship offers no stale send or pending actions',
      (tester) async {
    final c = FriendRequestController(
        RequestsFixture()..read = (_) async => restricted(own: false));
    addTearDown(c.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: RelationshipActions(userId: 2, controller: c))));
    await tester.pumpAndSettle();
    expect(find.text('Kết bạn'), findsNothing);
    expect(find.text('Phản hồi lời mời'), findsNothing);
    expect(find.text('Không thể tương tác với tài khoản này.'), findsOneWidget);
  });

  testWidgets(
      'reply sends the selected child to server and displays denied interaction without losing text',
      (tester) async {
    final repo = DeniedCommentsFixture()
      ..comments = [
        const CommentModel(
            id: 20,
            postId: 10,
            authorId: 3,
            authorDisplayName: 'C',
            text: 'Root',
            isAuthor: false),
        const CommentModel(
            id: 21,
            postId: 10,
            authorId: 2,
            authorDisplayName: 'B',
            text: 'Reply',
            parentCommentId: 20,
            isAuthor: false),
      ];
    final comments = CommentController(repo);
    final posts = PostController(FakePostRepository()..posts = [post(10)]);
    final auth = unauthenticatedTestController();
    addTearDown(() {
      comments.dispose();
      posts.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: PostDetailScreen(
            post: post(10),
            authController: auth,
            postController: posts,
            commentController: comments)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Xem 1 câu trả lời'));
    await tester.tap(find.text('Xem 1 câu trả lời'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trả lời').last);
    await tester.tap(find.text('Trả lời').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '@B Trả lời B');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('inline-comment-send')));
    await tester.pumpAndSettle();
    expect(repo.requestedParent,
        21); // The server checks B before flattening to C's root.
    expect(find.text('Không thể thực hiện tương tác với tài khoản này.'),
        findsOneWidget);
    expect(find.text('@B Trả lời B'), findsOneWidget);
  });

  testWidgets(
      'post detail submits intended like and shows server block denial with rollback',
      (tester) async {
    final repo = DeniedPostsFixture()..posts = [post(10)];
    final posts = PostController(repo);
    final comments = CommentController(FakeCommentRepository());
    final auth = unauthenticatedTestController();
    addTearDown(() {
      posts.dispose();
      comments.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: PostDetailScreen(
            post: repo.posts.single,
            authController: auth,
            postController: posts,
            commentController: comments)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thích').first);
    await tester.tap(find.text('Thích').first);
    await tester.pumpAndSettle();
    expect(repo.likeCalls, 1);
    expect(repo.unlikeCalls, 0);
    expect(find.text('Đã thích'), findsNothing);
    expect(find.text('Không thể thực hiện tương tác với tài khoản này.'),
        findsOneWidget);
  });
}
