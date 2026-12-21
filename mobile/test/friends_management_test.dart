import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/widgets/relationship_actions.dart';
import 'package:cirvia_mobile/features/friends/domain/models/friend_model.dart';
import 'package:cirvia_mobile/features/friends/domain/repositories/friends_repository.dart';
import 'package:cirvia_mobile/features/friends/data/repositories/friends_api_repository.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/screens/friends_screen.dart';
import 'package:cirvia_mobile/features/friends/presentation/widgets/friends_count_button.dart';
import 'package:cirvia_mobile/features/friends/presentation/widgets/unfriend_menu.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'friend_request_test.dart' show RequestsFixture;

// Test-only fixtures; production DI uses FriendsApiRepository.
FriendModel friend(int id) => FriendModel(
    userId: id,
    displayName: 'Bạn $id',
    bio: 'Tiểu sử $id',
    friendsSince: DateTime.utc(2026, 11, 11),
    version: 1);
FriendsPage friendsPage(List<int> ids,
        {int page = 0, int pages = 1, int? total, int? global}) =>
    FriendsPage(
        items: ids.map(friend).toList(),
        totalElements: total ?? ids.length,
        totalPages: pages,
        currentPage: page,
        totalFriends: global ?? total ?? ids.length);
RelationshipModel state(RelationshipState value, {int userId = 2}) =>
    RelationshipModel(
        userId: userId,
        state: value,
        version: value == RelationshipState.friends ? 1 : null);

class FriendsFixture implements FriendsRepository {
  final calls = <(String, int, int)>[];
  final removals = <(int, int)>[];
  Future<FriendsPage> Function(String, int, int) fetch =
      (_, __, ___) async => friendsPage([2]);
  Future<RelationshipModel> Function(int, int) remove =
      (id, _) async => state(RelationshipState.notFriends, userId: id);
  @override
  Future<FriendsPage> getFriends(
      {int? ownerId, String query = '', int page = 0, int size = 20}) {
    calls.add((query, page, size));
    return fetch(query, page, size);
  }

  @override
  Future<RelationshipModel> unfriend(int userId, int version) {
    removals.add((userId, version));
    return remove(userId, version);
  }
}

FriendsController makeController(
    FriendsFixture repo, FriendRequestController requests) {
  final controller = FriendsController(repo, requests);
  addTearDown(() {
    controller.dispose();
    requests.dispose();
  });
  return controller;
}

void main() {
  testWidgets(
      'debounces friend search and keeps global count independent of matches',
      (tester) async {
    final repo = FriendsFixture();
    repo.fetch = (q, _, __) async => q.isEmpty
        ? friendsPage([2, 3], global: 3)
        : friendsPage([2], global: 3);
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    await controller.refresh();
    expect(controller.totalFriends, 3);
    controller.setQuery('Bi');
    await tester.pump(const Duration(milliseconds: 300));
    controller.setQuery('Binh');
    await tester.pump(const Duration(milliseconds: 399));
    expect(repo.calls.length, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(repo.calls.last.$1, 'Binh');
    expect(controller.totalFriends, 3);
    expect(controller.matchedTotal, 1);
    controller.setQuery('x');
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.calls.length, 2);
    controller.setQuery('');
    await tester.pump();
    expect(repo.calls.last.$1, '');
    expect(controller.friends.length, 2);
  });

  test(
      'changing query invalidates responses immediately, before the next debounce',
      () async {
    final old = Completer<FriendsPage>();
    final repo = FriendsFixture();
    repo.fetch = (_, __, ___) => old.future;
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    controller.setQuery('Old');
    final pending = controller.refresh();
    controller.setQuery('New');
    old.complete(friendsPage([99]));
    await pending;
    expect(controller.friends, isEmpty);
    expect(controller.totalFriends, isNull);
    repo.fetch = (_, __, ___) async => friendsPage([2]);
    await controller.refresh();
    expect(controller.friends.single.userId, 2);
  });

  test(
      'pagination deduplicates, prevents duplicate load-more, and retries the same page',
      () async {
    final delayed = Completer<FriendsPage>();
    final repo = FriendsFixture();
    repo.fetch = (_, page, __) => page == 0
        ? Future.value(friendsPage([2, 3], pages: 2, total: 3))
        : delayed.future;
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    await controller.refresh();
    final more = controller.loadMore();
    await controller.loadMore();
    expect(repo.calls.length, 2);
    delayed.completeError(ApiException('Offline'));
    await more;
    expect(controller.friends.map((f) => f.userId), [2, 3]);
    expect(controller.moreError, 'Offline');
    repo.fetch = (_, page, __) async =>
        friendsPage([3, 4], page: page, pages: 2, total: 3);
    await controller.loadMore();
    expect(repo.calls.last.$2, 1);
    expect(controller.friends.map((f) => f.userId), [2, 3, 4]);
    expect(controller.hasMore, isFalse);
  });

  test('an older list cannot overwrite a newer count-only request', () async {
    final delayed = Completer<FriendsPage>();
    final repo = FriendsFixture();
    repo.fetch = (_, __, size) =>
        size == 1 ? Future.value(friendsPage([], global: 3)) : delayed.future;
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    final page = controller.refresh();
    await controller.loadCount();
    delayed.complete(friendsPage([2], global: 8));
    await page;
    expect(controller.totalFriends, 3);
    expect(controller.countLoading, isFalse);
  });

  test(
      'accepting a request refreshes list and count through the existing controller',
      () async {
    final source = RequestsFixture();
    final repo = FriendsFixture();
    final requests = FriendRequestController(source);
    final controller = makeController(repo, requests);
    await controller.refresh();
    repo.fetch = (_, __, ___) async => friendsPage([2, 3]);
    source.respondTo =
        (_, __, ___) async => state(RelationshipState.friends, userId: 3);
    await requests.respond(
        userId: 3,
        requestId: 30,
        version: 0,
        action: FriendRequestAction.accept);
    await Future<void>.delayed(Duration.zero);
    expect(controller.totalFriends, 2);
    expect(controller.friends.map((f) => f.userId), [2, 3]);
    expect(repo.calls.length, 2);
  });

  test(
      'unfriend waits for confirmation, blocks duplicate action and synchronizes all state',
      () async {
    final gate = Completer<RelationshipModel>();
    final source = RequestsFixture();
    final requests = FriendRequestController(source);
    final repo = FriendsFixture();
    repo.remove = (_, __) => gate.future;
    final controller = makeController(repo, requests);
    await controller.refresh();
    final pending = controller.unfriend(2, 1);
    expect(controller.friends.single.userId, 2);
    expect(controller.totalFriends, 1);
    expect(await controller.unfriend(2, 1), isFalse);
    expect(repo.removals.length, 1);
    repo.fetch = (_, __, ___) async => friendsPage([]);
    gate.complete(state(RelationshipState.notFriends));
    expect(await pending, isTrue);
    expect(controller.friends, isEmpty);
    expect(controller.totalFriends, 0);
    expect(requests.relationshipFor(2)!.state, RelationshipState.notFriends);
    expect(source.listCalls.toSet(), {(true, 0), (false, 0)});
  });

  test('failed unfriend preserves data and offers retry without success',
      () async {
    final repo = FriendsFixture();
    repo.remove =
        (_, __) async => throw ApiException('Mất mạng', code: 'NETWORK_ERROR');
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    await controller.refresh();
    expect(await controller.unfriend(2, 1), isFalse);
    expect(controller.totalFriends, 1);
    expect(controller.friends.single.userId, 2);
    expect(controller.actionError, contains('kiểm tra mạng'));
    repo.remove = (_, __) async => state(RelationshipState.notFriends);
    repo.fetch = (_, __, ___) async => friendsPage([]);
    expect(await controller.unfriend(2, 1), isTrue);
    expect(controller.actionError, isNull);
  });

  test('409 reloads authoritative state and counts without reporting success',
      () async {
    final source = RequestsFixture();
    source.read = (_) async => state(RelationshipState.notFriends);
    final requests = FriendRequestController(source);
    final repo = FriendsFixture();
    repo.remove =
        (_, __) async => throw ApiException('Changed', statusCode: 409);
    final controller = makeController(repo, requests);
    await controller.refresh();
    repo.fetch = (_, __, ___) async => friendsPage([]);
    expect(await controller.unfriend(2, 1), isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(controller.totalFriends, 0);
    expect(controller.friends, isEmpty);
    expect(controller.actionError, contains('đã thay đổi'));
    expect(source.reads, 1);
  });

  test('logout ignores old page/count/removal responses and pending debounce',
      () async {
    final oldPage = Completer<FriendsPage>(),
        oldCount = Completer<FriendsPage>();
    final oldRemove = Completer<RelationshipModel>();
    final repo = FriendsFixture();
    repo.fetch = (_, __, size) => size == 1 ? oldCount.future : oldPage.future;
    repo.remove = (_, __) => oldRemove.future;
    final requests = FriendRequestController(RequestsFixture());
    final controller = makeController(repo, requests);
    final page = controller.refresh(),
        count = controller.loadCount(),
        remove = controller.unfriend(2, 1);
    controller.setQuery('Delayed');
    requests.clear();
    controller.clear();
    oldPage.complete(friendsPage([2]));
    oldCount.complete(friendsPage([2]));
    oldRemove.complete(state(RelationshipState.notFriends));
    await Future.wait([page, count]);
    expect(await remove, isFalse);
    expect(controller.friends, isEmpty);
    expect(controller.totalFriends, isNull);
    expect(controller.query, isEmpty);
  });

  test(
      'newer relationship read prevents an older accepted page from restoring stale state',
      () async {
    final old = Completer<FriendsPage>();
    int calls = 0;
    final repo = FriendsFixture();
    repo.fetch = (_, __, ___) =>
        ++calls == 1 ? old.future : Future.value(friendsPage([]));
    final source = RequestsFixture();
    source.read = (_) async => state(RelationshipState.notFriends);
    final requests = FriendRequestController(source);
    final controller = makeController(repo, requests);
    final page = controller.refresh();
    await requests.loadRelationship(2);
    old.complete(friendsPage([2]));
    await page;
    await Future<void>.delayed(Duration.zero);
    expect(requests.relationshipFor(2)!.state, RelationshipState.notFriends);
    expect(controller.friends, isEmpty);
  });

  test(
      'repository encodes search, sends version and preserves server metadata/public fields',
      () async {
    final api = ApiClient(client: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer test-only-token');
      if (request.method == 'DELETE') {
        expect(request.url.path, '/api/v1/friends/2');
        expect(request.url.queryParameters, {'version': '1'});
        return http.Response(
            '{"userId":2,"state":"NOT_FRIENDS","requestId":null,"version":null}',
            200);
      }
      expect(request.url.queryParameters['q'], 'Bình & %_!');
      return http.Response(
          jsonEncode({
            'content': [
              {
                'userId': 2,
                'displayName': 'Bình',
                'bio': null,
                'avatarId': null,
                'friendsSince': '2026-11-11T01:02:03Z',
                'version': 1
              }
            ],
            'totalElements': 1,
            'totalPages': 1,
            'number': 0,
            'totalFriends': 9
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }))
      ..setAuthToken('test-only-token');
    final repo = FriendsApiRepository(api);
    final result = await repo.getFriends(query: 'Bình & %_!');
    expect(result.totalFriends, 9);
    expect(result.totalElements, 1);
    expect(result.items.single.displayName, 'Bình');
    expect(
        result.items.single.friendsSince, DateTime.utc(2026, 11, 11, 1, 2, 3));
    expect((await repo.unfriend(2, 1)).state, RelationshipState.notFriends);
  });

  test('malformed metadata and unconfirmed removal responses are rejected',
      () async {
    final malformed = FriendsApiRepository(ApiClient(
        client: MockClient((_) async => http.Response('{"content":[]}', 200))));
    await expectLater(malformed.getFriends(), throwsA(isA<ApiException>()));
    final wrongState = FriendsApiRepository(ApiClient(
        client: MockClient((_) async => http.Response(
            '{"userId":2,"state":"FRIENDS","requestId":null,"version":1}',
            200))));
    await expectLater(wrongState.unfriend(2, 1), throwsA(isA<ApiException>()));
  });

  testWidgets(
      'canceling dialog does not mutate; confirmation waits for server and updates count',
      (tester) async {
    final gate = Completer<RelationshipModel>();
    final repo = FriendsFixture();
    repo.remove = (_, __) => gate.future;
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: FriendsScreen(controller: controller)));
    await tester.pumpAndSettle();
    expect(find.text('1 bạn bè'), findsOneWidget);
    await tester.tap(find.byTooltip('Tùy chọn bạn bè'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy kết bạn'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn có chắc muốn hủy kết bạn với người dùng này?'),
        findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.removals, isEmpty);
    await tester.tap(find.byTooltip('Tùy chọn bạn bè'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy kết bạn'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hủy kết bạn'));
    await tester.pump();
    expect(find.text('Bạn 2'), findsOneWidget);
    expect(find.text('Đã hủy kết bạn.'), findsNothing);
    repo.fetch = (_, __, ___) async => friendsPage([]);
    gate.complete(state(RelationshipState.notFriends));
    await tester.pumpAndSettle();
    expect(find.text('Bạn 2'), findsNothing);
    expect(find.text('0 bạn bè'), findsOneWidget);
    expect(find.text('Đã hủy kết bạn.'), findsOneWidget);
    expect(find.text('Khám phá người dùng'), findsOneWidget);
  });

  testWidgets(
      'public profile options synchronize existing relationship button after unfriend',
      (tester) async {
    final repo = FriendsFixture();
    final source = RequestsFixture();
    source.read = (_) async => state(RelationshipState.friends);
    final requests = FriendRequestController(source);
    final controller = makeController(repo, requests);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: RelationshipActions(
                userId: 2,
                controller: requests,
                friendsOptions:
                    UnfriendMenu(userId: 2, controller: controller)))));
    await tester.pumpAndSettle();
    expect(find.text('Bạn bè'), findsOneWidget);
    await tester.tap(find.byTooltip('Tùy chọn bạn bè'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy kết bạn'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hủy kết bạn'));
    await tester.pumpAndSettle();
    expect(find.text('Kết bạn'), findsOneWidget);
    expect(find.text('Bạn bè'), findsNothing);
    expect(repo.removals.single, (2, 1));
  });

  testWidgets(
      'friend navigation passes the user ID and preserves search on return',
      (tester) async {
    final repo = FriendsFixture();
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    controller.setQuery('Binh');
    Object? selected;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: FriendsScreen(controller: controller),
        onGenerateRoute: (settings) {
          selected = settings.arguments;
          return MaterialPageRoute<void>(
              builder: (_) =>
                  Scaffold(appBar: AppBar(title: const Text('Hồ sơ test'))));
        }));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bạn 2'));
    await tester.pumpAndSettle();
    expect(selected, 2);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Binh'), findsOneWidget);
    expect(find.text('Bạn 2'), findsOneWidget);
  });

  testWidgets('unknown count is not displayed as a hardcoded zero',
      (tester) async {
    final gate = Completer<FriendsPage>();
    final repo = FriendsFixture();
    repo.fetch = (_, __, ___) => gate.future;
    final controller =
        makeController(repo, FriendRequestController(RequestsFixture()));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: FriendsCountButton(controller: controller))));
    final count = controller.loadCount();
    await tester.pump();
    expect(find.text('Bạn bè (0)'), findsNothing);
    gate.complete(friendsPage([]));
    await count;
    await tester.pumpAndSettle();
    expect(find.text('Bạn bè (0)'), findsOneWidget);
    expect(repo.calls.single.$3, 1);
  });
}
