import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friends/data/repositories/friends_api_repository.dart';
import 'package:cirvia_mobile/features/friends/domain/models/friend_model.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/screens/friends_screen.dart';
import 'package:cirvia_mobile/features/profile/data/dto/public_profile_dto.dart';
import 'package:cirvia_mobile/features/profile/data/mappers/public_profile_mapper.dart';
import 'package:cirvia_mobile/features/profile/domain/models/public_profile_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/profile/presentation/controllers/profile_controller.dart';
import 'package:cirvia_mobile/features/profile/presentation/widgets/profile_friends_statistic.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/domain/models/user_model.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:cirvia_mobile/features/blocking/presentation/controllers/blocking_controller.dart';
import 'package:cirvia_mobile/features/notices/presentation/controllers/friend_notification_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'friend_request_test.dart' show RequestsFixture;
import 'friends_management_test.dart' show FriendsFixture, friendsPage, state;
import 'profile_controller_test.dart' show Profiles, page;
import 'post_controller_test.dart' show FakePostRepository;
import 'friend_notification_test.dart' show NotificationFixture;
import 'user_blocking_test.dart' show BlockingFixture;

class PrivacyAuth extends AuthController {
  PrivacyAuth()
      : super(
            authRepository: AuthApiRepository(ApiClient(
                client: MockClient((_) async => http.Response('', 401)))),
            sessionManager: SessionManager());
  @override
  UserModel get currentUser => const UserModel(
      id: 1,
      email: 'a@cirvia.test',
      displayName: 'A',
      role: UserRole.user,
      status: UserStatus.active);
  @override
  Future<void> refreshCurrentUser() async {}
}

class OwnerFixture extends FriendsFixture {
  final owners = <int?>[];
  @override
  Future<FriendsPage> getFriends(
      {int? ownerId, String query = '', int page = 0, int size = 20}) {
    owners.add(ownerId);
    return super
        .getFriends(ownerId: ownerId, query: query, page: page, size: size);
  }
}

class PrivacyProfiles extends Profiles {
  Future<PublicProfileModel> Function() identity = () async =>
      const PublicProfileModel(
          id: 2, displayName: 'Owner B', totalPostCount: 0, friendsCount: 4);
  @override
  Future<PublicProfileModel> getPublicProfile(int userId) => identity();
  @override
  Future<PaginatedResult<PostModel>> getUserPostsPaginated(int userId,
          {int page = 0, int size = 10}) async =>
      // Fixtures only in test scope; runtime uses REST repositories.
      pageResult();
  PaginatedResult<PostModel> pageResult() => page(0, [], total: 0);
}

void main() {
  FriendsController guest(OwnerFixture repo,
      [FriendRequestController? relationships]) {
    final requests =
        relationships ?? FriendRequestController(RequestsFixture());
    final c = FriendsController(repo, requests, ownerId: 2);
    addTearDown(() {
      c.dispose();
      requests.dispose();
    });
    return c;
  }

  for (final mode in ['owner', 'accepted', 'restricted']) {
    testWidgets('360px actual Profile screen friend statistic: $mode',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final own = mode == 'owner', restricted = mode == 'restricted';
      final source = RequestsFixture()
        ..read = (_) async => state(restricted
            ? RelationshipState.notFriends
            : RelationshipState.friends);
      final requests = FriendRequestController(source);
      final postsRepo = FakePostRepository()..posts = [];
      final profilesRepo = PrivacyProfiles()
        ..identity = () async => PublicProfileModel(
            id: own ? 1 : 2,
            displayName: 'Profile owner',
            totalPostCount: 0,
            friendsCount: restricted ? null : 4);
      final profile =
          ProfileController(postsRepo, profilesRepo, own ? null : 2, requests);
      final friends = FriendsController(
          FriendsFixture()
            ..fetch = (_, __, ___) async => friendsPage([3], global: 9),
          requests);
      final notices =
          FriendNotificationController(NotificationFixture(), requests);
      final blocking = BlockingController(BlockingFixture(), requests);
      final posts = PostController(postsRepo);
      final auth = PrivacyAuth();
      addTearDown(() {
        if (own) profile.dispose();
        friends.dispose();
        notices.dispose();
        blocking.dispose();
        posts.dispose();
        auth.dispose();
        requests.dispose();
      });
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: ProfileScreen(
              authController: auth,
              profileController: profile,
              postController: posts,
              friendRequestController: requests,
              friendsController: friends,
              notificationController: notices,
              blockingController: blocking),
          onGenerateRoute: (settings) {
            opened++;
            expect(settings.name, '/friends');
            expect(settings.arguments, own ? null : 2);
            return MaterialPageRoute(
                builder: (_) => Scaffold(
                    appBar: AppBar(), body: const Text('Danh sách đã mở')));
          }));
      await tester.pumpAndSettle();
      final statistic = find.byType(ProfileFriendsStatistic);
      await tester.ensureVisible(statistic);
      await tester.pumpAndSettle();
      if (restricted) {
        expect(find.text('Chỉ bạn bè'), findsOneWidget);
        expect(find.descendant(of: statistic, matching: find.text('4')),
            findsNothing);
        await tester.tap(statistic);
        expect(opened, 0);
      } else {
        expect(
            find.descendant(
                of: statistic, matching: find.text(own ? '9' : '4')),
            findsOneWidget);
        await tester.tap(statistic);
        await tester.pumpAndSettle();
        expect(find.text('Danh sách đã mở'), findsOneWidget);
        expect(opened, 1);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test(
      'missing friendsCount stays restricted while authorized zero is preserved',
      () {
    final source = <String, dynamic>{
      'id': 2,
      'displayName': 'B',
      'totalPostCount': 0
    };
    final hidden = PublicProfileDto.fromJson(source);
    expect(hidden.toJson().containsKey('friendsCount'), isFalse);
    expect(PublicProfileMapper.toDomain(hidden).friendsCount, isNull);
    final visible = PublicProfileMapper.toDomain(
        PublicProfileDto.fromJson({...source, 'friendsCount': 0}));
    expect(visible.friendsCount, 0);
    expect(visible.copyWith(clearFriendsCount: true).friendsCount, isNull);
  });

  test(
      'repository targets owner endpoint with real pagination and propagates denial',
      () async {
    var denied = false;
    final repo =
        FriendsApiRepository(ApiClient(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/users/2/friends');
      expect(request.url.queryParameters,
          {'q': 'Bình & %', 'page': '1', 'size': '1'});
      if (denied) {
        return http.Response(
            jsonEncode({'code': 'FORBIDDEN', 'message': 'Chỉ bạn bè'}), 403,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(
          jsonEncode({
            'content': [],
            'number': 1,
            'totalPages': 2,
            'totalElements': 2,
            'totalFriends': 8
          }),
          200);
    })));
    expect(
        (await repo.getFriends(ownerId: 2, query: 'Bình & %', page: 1, size: 1))
            .totalFriends,
        8);
    denied = true;
    await expectLater(
        repo.getFriends(ownerId: 2, query: 'Bình & %', page: 1, size: 1),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 403)));
  });

  test(
      'another owner list never merges their friends into my relationship cache or permits removal',
      () async {
    final repo = OwnerFixture()
      ..fetch = (_, __, ___) async => friendsPage([3], global: 9);
    final requests = FriendRequestController(RequestsFixture());
    final c = guest(repo, requests);
    await c.refresh();
    expect(repo.owners, [2]);
    expect(c.totalFriends, 9);
    expect(requests.relationshipFor(3), isNull);
    expect(await c.unfriend(3, 1), isFalse);
    expect(repo.removals, isEmpty);
  });

  test(
      'a denied later page clears old rows and count and invalidates a pending count',
      () async {
    final gate = Completer<FriendsPage>();
    final repo = OwnerFixture()
      ..fetch = (_, __, ___) async => friendsPage([3], pages: 2, total: 2);
    final c = guest(repo);
    await c.refresh();
    repo.fetch = (_, __, size) => size == 1
        ? gate.future
        : Future.error(ApiException('Chỉ bạn bè', statusCode: 403));
    final count = c.loadCount();
    await c.loadMore();
    expect(c.friends, isEmpty);
    expect(c.totalFriends, isNull);
    expect(c.hasMore, isFalse);
    gate.complete(friendsPage([99], global: 88));
    await count;
    expect(c.totalFriends, isNull);
    expect(c.error, 'Chỉ bạn bè');
  });

  test(
      'denied count invalidates an older list instead of restoring hidden data',
      () async {
    final gate = Completer<FriendsPage>();
    final repo = OwnerFixture()..fetch = (_, __, ___) => gate.future;
    final c = guest(repo);
    final pending = c.refresh();
    repo.fetch = (_, __, ___) async =>
        throw ApiException('Không thể xem', statusCode: 404);
    await c.loadCount();
    gate.complete(friendsPage([99], global: 88));
    await pending;
    expect(c.friends, isEmpty);
    expect(c.totalFriends, isNull);
    expect(c.loading, isFalse);
  });

  test(
      'local unfriend immediately clears owner data before new authorization response',
      () async {
    final gate = Completer<FriendsPage>();
    final repo = OwnerFixture();
    final requests = FriendRequestController(RequestsFixture());
    final c = guest(repo, requests);
    await c.refresh();
    repo.fetch = (_, __, ___) => gate.future;
    await requests.updateFriendship(
        2, () async => state(RelationshipState.notFriends));
    expect(c.friends, isEmpty);
    expect(c.totalFriends, isNull);
    gate.completeError(ApiException('Chỉ bạn bè', statusCode: 403));
    await Future<void>.delayed(Duration.zero);
    expect(c.error, 'Chỉ bạn bè');
  });

  test(
      'logout clears route-scoped data and ignores the previous session response',
      () async {
    final gate = Completer<FriendsPage>();
    final repo = OwnerFixture()..fetch = (_, __, ___) => gate.future;
    final requests = FriendRequestController(RequestsFixture());
    final c = guest(repo, requests);
    final pending = c.refresh();
    requests.clear();
    gate.complete(friendsPage([99], global: 88));
    await pending;
    expect(c.friends, isEmpty);
    expect(c.totalFriends, isNull);
  });

  testWidgets(
      'guest screen reuses list and opens user profile without owner management actions',
      (tester) async {
    final repo = OwnerFixture()..fetch = (_, __, ___) async => friendsPage([3]);
    final c = guest(repo);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: FriendsScreen(controller: c),
        onGenerateRoute: (settings) {
          expect(settings.name, '/public-profile');
          expect(settings.arguments, 3);
          return MaterialPageRoute(
              builder: (_) =>
                  Scaffold(appBar: AppBar(), body: const Text('Hồ sơ C')));
        }));
    await tester.pumpAndSettle();
    expect(find.text('1 bạn bè'), findsOneWidget);
    expect(find.byTooltip('Tùy chọn bạn bè'), findsNothing);
    expect(find.byTooltip('Lời mời kết bạn'), findsNothing);
    await tester.tap(find.text('Bạn 3'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ C'), findsOneWidget);
    repo.fetch =
        (_, __, ___) async => throw ApiException('Chỉ bạn bè', statusCode: 403);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Bạn 3'), findsNothing);
    expect(find.text('1 bạn bè'), findsNothing);
    expect(find.text('Chỉ bạn bè'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'friends statistic locks restricted count, accepts real zero and disables unknown',
      (tester) async {
    var taps = 0;
    Future<void> show(int? count, bool restricted) =>
        tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: Row(children: [
          Expanded(
              child: ProfileFriendsStatistic(
                  count: count,
                  restricted: restricted,
                  onTap: () {
                    taps++;
                  }))
        ]))));
    await show(null, true);
    expect(find.text('Chỉ bạn bè'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('0'), findsNothing);
    await tester.tap(find.text('Bạn bè'));
    expect(taps, 0);
    await show(0, false);
    await tester.tap(find.text('Bạn bè'));
    expect(taps, 1);
    await show(null, false);
    await tester.tap(find.text('Bạn bè'));
    expect(taps, 1);
  });

  test(
      'profile count is invalidated immediately and reloaded on unfriend and accept',
      () async {
    final requests = FriendRequestController(RequestsFixture());
    final repo = PrivacyProfiles();
    final c = ProfileController(FakePostRepository(), repo, 2, requests);
    addTearDown(() {
      c.dispose();
      requests.dispose();
    });
    await c.loadProfilePosts();
    expect(c.publicProfile?.friendsCount, 4);
    final gate = Completer<PublicProfileModel>();
    repo.identity = () => gate.future;
    await requests.updateFriendship(
        2, () async => state(RelationshipState.notFriends));
    expect(c.publicProfile?.friendsCount, isNull);
    gate.complete(
        const PublicProfileModel(id: 2, displayName: 'B', totalPostCount: 0));
    await Future<void>.delayed(Duration.zero);
    expect(c.publicProfile?.friendsCount, isNull);
    repo.identity = () async => const PublicProfileModel(
        id: 2, displayName: 'B', totalPostCount: 0, friendsCount: 5);
    await requests.updateFriendship(
        2, () async => state(RelationshipState.friends));
    await Future<void>.delayed(Duration.zero);
    expect(c.publicProfile?.friendsCount, 5);
  });
}
