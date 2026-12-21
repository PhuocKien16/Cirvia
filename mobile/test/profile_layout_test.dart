import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/domain/models/user_model.dart';
import 'package:cirvia_mobile/features/blocking/presentation/controllers/blocking_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friends/presentation/controllers/friends_controller.dart';
import 'package:cirvia_mobile/features/notices/presentation/controllers/friend_notification_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/saved_posts_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/features/profile/domain/models/public_profile_model.dart';
import 'package:cirvia_mobile/features/profile/presentation/controllers/profile_controller.dart';
import 'package:cirvia_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:cirvia_mobile/features/profile/presentation/widgets/profile_statistic_tile.dart';
import 'package:cirvia_mobile/features/profile/presentation/widgets/profile_friends_statistic.dart';
import 'package:cirvia_mobile/features/profile/presentation/widgets/profile_action_buttons.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'friend_privacy_test.dart' show PrivacyAuth, PrivacyProfiles;
import 'friend_request_test.dart' show RequestsFixture, relation;
import 'friends_management_test.dart' show FriendsFixture, friendsPage, state;
import 'friend_notification_test.dart' show NotificationFixture;
import 'post_controller_test.dart' show FakePostRepository;
import 'profile_controller_test.dart' as data;
import 'user_blocking_test.dart' show BlockingFixture;

ThemeData profileTestTheme() {
  final theme = AppTheme.lightTheme;
  return theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'ProfileTestRoboto'));
}

// Controlled repositories only in tests. Native screenshots use the existing real API/session.
class LayoutAuth extends PrivacyAuth {
  String name = 'Tên thật từ API';
  String? bio = 'Tiểu sử từ dữ liệu người dùng';
  DateTime? createdAt = DateTime.utc(2020, 3, 17);
  int refreshes = 0;
  @override
  UserModel get currentUser => UserModel(
      id: 1,
      email: 'layout@cirvia.test',
      displayName: name,
      bio: bio,
      createdAt: createdAt,
      role: UserRole.user,
      status: UserStatus.active);
  @override
  Future<void> refreshCurrentUser() async {
    refreshes++;
  }
}

class LayoutPosts extends FakePostRepository {
  final pages = <int>[];
  @override
  Future<PaginatedResult<PostModel>> getMyPostsPaginated(
      {int page = 0, int size = 10}) async {
    pages.add(page);
    return PaginatedResult(
        items: [data.post(101 + page)],
        totalElements: 23,
        totalPages: 3,
        currentPage: page);
  }
}

class ProfileHarness {
  final auth = LayoutAuth();
  final requestsRepo = RequestsFixture();
  late final requests = FriendRequestController(requestsRepo);
  final postsRepo = LayoutPosts();
  final profiles = PrivacyProfiles();
  late final profile = ProfileController(
      postsRepo, profiles, public ? 2 : null, requests, saved);
  late final posts = PostController(postsRepo, savedPosts: saved);
  final SavedPostsController? saved;
  late final friends = FriendsController(
      FriendsFixture()
        ..fetch = (_, __, ___) async => friendsPage([2], global: 9),
      requests);
  late final notices =
      FriendNotificationController(NotificationFixture(), requests);
  late final blocking = BlockingController(BlockingFixture(), requests);
  final bool public;
  final bool restricted;
  final routes = <RouteSettings>[];
  ProfileHarness({this.public = false, this.restricted = false, this.saved}) {
    profiles.identity = () async => PublicProfileModel(
        id: public ? 2 : 1,
        displayName: 'Người dùng từ API',
        bio: 'Tiểu sử public từ API',
        createdAt: DateTime.utc(2019, 7, 2),
        totalPostCount: 17,
        friendsCount: restricted ? null : 7);
  }
  void dispose() {
    if (!public) profile.dispose();
    posts.dispose();
    friends.dispose();
    notices.dispose();
    blocking.dispose();
    auth.dispose();
    requests.dispose();
  }

  Future<void> mount(WidgetTester tester, double width,
      {double textScale = 1}) async {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      dispose();
    });
    if (public) {
      await requests.updateFriendship(
          2,
          () async => state(restricted
              ? RelationshipState.notFriends
              : RelationshipState.friends));
    }
    await tester.pumpWidget(MaterialApp(
        theme: profileTestTheme(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!),
        home: ProfileScreen(
            authController: auth,
            profileController: profile,
            postController: posts,
            friendRequestController: requests,
            friendsController: friends,
            notificationController: notices,
            blockingController: blocking),
        onGenerateRoute: (settings) {
          routes.add(settings);
          return MaterialPageRoute(
              builder: (context) => Scaffold(
                  appBar: AppBar(),
                  body: TextButton(
                      onPressed: () {
                        if (settings.name == '/edit-profile') {
                          auth.name = 'Tên sau khi chỉnh sửa';
                        }
                        Navigator.of(context)
                            .pop(settings.name == '/edit-profile');
                      },
                      child: const Text('Quay lại'))));
        }));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('Profile opened from Feed returns to the existing route',
      (tester) async {
    final h = ProfileHarness();
    addTearDown(h.dispose);
    var newFeedRoutes = 0;
    await tester.pumpWidget(MaterialApp(
      theme: profileTestTheme(),
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileScreen(
                          openedFromFeed: true,
                          authController: h.auth,
                          profileController: h.profile,
                          postController: h.posts,
                          friendRequestController: h.requests,
                          friendsController: h.friends,
                          notificationController: h.notices,
                          blockingController: h.blocking))),
                  child: const Text('Existing Feed')))),
      onGenerateRoute: (_) {
        newFeedRoutes++;
        return MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('New Feed')));
      },
    ));
    await tester.tap(find.text('Existing Feed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('main-nav-0')));
    await tester.pumpAndSettle();
    expect(find.text('Existing Feed'), findsOneWidget);
    expect(newFeedRoutes, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  setUpAll(() async {
    // Android uses Roboto. Ahem's wide glyphs overflow existing PostCard rows
    // artificially; load the SDK's real Android font without changing runtime UI.
    final configuration = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await configuration.readAsString())['packages'] as List;
    final flutter = packages.singleWhere((p) => p['name'] == 'flutter');
    final sdk = Directory.fromUri(
            configuration.uri.resolve(flutter['rootUri'] as String))
        .parent
        .parent;
    final loader = FontLoader('ProfileTestRoboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      final bytes = await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });
  for (final width in [360.0, 430.0]) {
    testWidgets(
        'exact Profile hierarchy, two equal statistics and two equal actions at $width dp',
        (tester) async {
      final h = ProfileHarness();
      await h.mount(tester, width);
      expect(find.byType(ProfileStatisticTile), findsNWidgets(2));
      expect(find.text('Bài chưa xóa'), findsNothing);
      expect(find.text('Bài công khai'), findsNothing);
      expect(find.text('Bài viết'), findsOneWidget);
      expect(find.text('Bạn bè'), findsOneWidget);
      expect(find.text('23'),
          findsOneWidget); // Server total, not the single loaded post or published count 17.
      expect(find.text('9'), findsOneWidget);
      expect(find.text('Tham gia tháng 3, 2020'), findsOneWidget);
      final cover = tester.getRect(find.byKey(const ValueKey('profile-cover')));
      final avatar =
          tester.getRect(find.byKey(const ValueKey('profile-avatar-border')));
      final name =
          tester.getRect(find.byKey(const ValueKey('profile-display-name')));
      final bio =
          tester.getRect(find.byKey(const ValueKey('profile-biography')));
      final joined =
          tester.getRect(find.byKey(const ValueKey('profile-joined-date')));
      final stat =
          tester.getRect(find.byKey(const ValueKey('profile-statistics')));
      final postStat =
          tester.getRect(find.byKey(const ValueKey('profile-posts-statistic')));
      final friendStat = tester.getRect(find.byType(ProfileFriendsStatistic));
      final edit =
          tester.getRect(find.byKey(const ValueKey('profile-edit-button')));
      final requests =
          tester.getRect(find.byKey(const ValueKey('profile-requests-button')));
      final heading =
          tester.getRect(find.byKey(const ValueKey('profile-posts-heading')));
      expect(cover.width, width);
      expect(cover.height, inInclusiveRange(105, 120));
      expect(avatar.left, 16);
      expect(avatar.size, const Size(88, 88));
      expect(avatar.center.dy, cover.bottom);
      expect(avatar.top, lessThan(cover.bottom));
      expect(avatar.bottom, greaterThan(cover.bottom));
      final border = tester.widget<Container>(
          find.byKey(const ValueKey('profile-avatar-border')));
      expect((border.decoration as BoxDecoration).color, Colors.white);
      expect(name.top, greaterThanOrEqualTo(avatar.bottom));
      expect(bio.top, greaterThan(name.bottom));
      expect(joined.top, greaterThan(bio.bottom));
      expect(stat.top, greaterThan(joined.bottom));
      expect(postStat.width, friendStat.width);
      expect(postStat.height, friendStat.height);
      expect(edit.top, greaterThanOrEqualTo(stat.bottom));
      expect(requests.top, edit.top);
      expect(edit.width, requests.width);
      expect(edit.height, requests.height);
      expect(edit.height, 48);
      expect(edit.right + 12, requests.left);
      expect(heading.top, greaterThan(edit.bottom));
      final filled = tester.widget<FilledButton>(
          find.byKey(const ValueKey('profile-edit-button')));
      final outlined = tester.widget<OutlinedButton>(
          find.byKey(const ValueKey('profile-requests-button')));
      expect(filled.style!.backgroundColor!.resolve({}),
          CommunityTheme.primaryColor);
      expect(filled.style!.foregroundColor!.resolve({}), Colors.white);
      expect(
          filled.style!.shape!.resolve({}), outlined.style!.shape!.resolve({}));
      expect(find.byType(PostCardWidget), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
      'edit, requests and friends retain existing routes and edit return refreshes API data',
      (tester) async {
    final h = ProfileHarness();
    await h.mount(tester, 360);
    for (final entry in [
      ('profile-edit-button', '/edit-profile'),
      ('profile-requests-button', '/friend-requests')
    ]) {
      final button = find.byKey(ValueKey(entry.$1));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(h.routes.last.name, entry.$2);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
    }
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('profile-display-name')))
            .data,
        'Tên sau khi chỉnh sửa');
    expect(h.auth.refreshes, greaterThan(1));
    final friends = find.byType(ProfileFriendsStatistic);
    await tester.ensureVisible(friends);
    await tester.tap(friends);
    await tester.pumpAndSettle();
    expect(h.routes.last.name, '/friends');
    expect(h.routes.last.arguments, isNull);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    await h.profile.loadMorePosts();
    await tester.pumpAndSettle();
    expect(h.postsRepo.pages.last, 1);
    expect(h.profile.totalPostCount, 23);
    expect(h.profile.myPosts.length, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('missing biography and join date do not invent personal details',
      (tester) async {
    final h = ProfileHarness();
    h.auth.bio = null;
    h.auth.createdAt = null;
    await h.mount(tester, 360);
    expect(find.byKey(const ValueKey('profile-biography')), findsNothing);
    expect(find.byKey(const ValueKey('profile-joined-date')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('profile-avatar-border')),
            matching: find.text('T')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final action in [
    FriendRequestAction.accept,
    FriendRequestAction.reject
  ]) {
    testWidgets(
        'incoming paired $action uses existing versioned handler and prevents duplicate submission',
        (tester) async {
      final h = ProfileHarness(public: true, restricted: true);
      h.requestsRepo.read =
          (_) async => relation(RelationshipState.requestReceived);
      final pending = Completer<RelationshipModel>();
      h.requestsRepo.respondTo = (_, __, ___) => pending.future;
      await h.mount(tester, 360, textScale: 1.3);
      final accept = find.byKey(const ValueKey('profile-accept-request'));
      final reject = find.byKey(const ValueKey('profile-reject-request'));
      await tester.ensureVisible(accept);
      final a = tester.getRect(accept), r = tester.getRect(reject);
      expect(a.top, r.top);
      expect(a.size, r.size);
      expect(a.right + 12, r.left);
      await tester.tap(action == FriendRequestAction.accept ? accept : reject);
      await tester.pump();
      expect(tester.widget<FilledButton>(accept).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(reject).onPressed, isNull);
      expect(h.requestsRepo.actions, [(10, 4, action)]);
      pending.complete(relation(action == FriendRequestAction.accept
          ? RelationshipState.friends
          : RelationshipState.notFriends));
      await tester.pumpAndSettle();
      expect(h.requestsRepo.actions.length, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final restricted in [false, true]) {
    testWidgets(
        '430dp public Profile preserves friends privacy: restricted=$restricted',
        (tester) async {
      final h = ProfileHarness(public: true, restricted: restricted);
      await h.mount(tester, 430);
      expect(tester.widget<Text>(find.text('Hồ sơ')).style?.color,
          CommunityTheme.textPrimaryColor);
      expect(find.byType(ProfileStatisticTile), findsNWidgets(2));
      expect(find.byKey(const ValueKey('profile-edit-button')), findsNothing);
      expect(find.text('Tham gia tháng 7, 2019'), findsOneWidget);
      final statistic = find.byType(ProfileFriendsStatistic);
      if (restricted) {
        expect(find.text('Chỉ bạn bè'), findsOneWidget);
        expect(find.byIcon(Icons.lock_outline), findsOneWidget);
        expect(find.text('7'), findsNothing);
      } else {
        expect(find.text('7'), findsOneWidget);
      }
      await tester.ensureVisible(statistic);
      await tester.tap(statistic);
      await tester.pumpAndSettle();
      if (restricted) {
        expect(h.routes, isEmpty);
      } else {
        expect(h.routes.last.name, '/friends');
        expect(h.routes.last.arguments, 2);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final width in [360.0, 430.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final public in [false, true]) {
        testWidgets('D2 full identity wraps at $width / $scale, public=$public',
            (tester) async {
          final h = ProfileHarness(public: public);
          const name =
              'Nguyễn Thị Hoàng Anh với tên tiếng Việt rất dài cần xuống dòng';
          const bio =
              'Tiểu sử tiếng Việt nhiều dòng với dấu đầy đủ, nội dung dài vẫn đọc rõ trên màn hình nhỏ.';
          h.auth.name = name;
          h.auth.bio = bio;
          h.profiles.identity = () async => const PublicProfileModel(
              id: 2,
              displayName: name,
              bio: bio,
              friendsCount: 7,
              totalPostCount: 17);
          await h.mount(tester, width, textScale: scale);
          final cover =
              tester.getRect(find.byKey(const ValueKey('profile-cover')));
          final avatar = tester
              .getRect(find.byKey(const ValueKey('profile-avatar-border')));
          final identity = tester
              .getRect(find.byKey(const ValueKey('profile-display-name')));
          expect(avatar.center.dy, cover.bottom);
          expect(avatar.width, 88);
          expect(identity.top, greaterThanOrEqualTo(avatar.bottom));
          expect(identity.right, lessThanOrEqualTo(width - 16));
          expect(
              tester
                  .widget<Text>(
                      find.byKey(const ValueKey('profile-display-name')))
                  .data,
              name);
          expect(find.text(bio), findsOneWidget);
          if (public) {
            expect(find.text('Đã lưu'), findsNothing);
            expect(find.byKey(const ValueKey('profile-edit-button')),
                findsNothing);
            expect(find.byTooltip('Cài đặt & quyền riêng tư'), findsNothing);
            expect(find.text('layout@cirvia.test'), findsNothing);
          }
          await tester.drag(find.byType(ListView).first, const Offset(0, -500));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
    testWidgets(
        'paired actions wrap full labels without overflow at $width dp and 130% text',
        (tester) async {
      tester.view.physicalSize = Size(width, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
              data: MediaQueryData(
                  size: Size(width, 500),
                  textScaler: const TextScaler.linear(1.3)),
              child: Scaffold(
                  body: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ProfileActionButtons(
                          onEdit: () {}, onRequests: () {}))))));
      final edit =
          tester.getRect(find.byKey(const ValueKey('profile-edit-button')));
      final requests =
          tester.getRect(find.byKey(const ValueKey('profile-requests-button')));
      expect(edit.size, requests.size);
      expect(edit.top, requests.top);
      expect(tester.takeException(), isNull);
    });
  }
}
