import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/feed/presentation/screens/feed_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:cirvia_mobile/shared/widgets/bottom_nav_bar.dart';
import 'package:cirvia_mobile/shared/widgets/cirvia_wordmark.dart';
import 'package:cirvia_mobile/shared/widgets/profile_avatar.dart';
import 'package:cirvia_mobile/features/stories/presentation/controllers/stories_controller.dart';
import 'support/story_fixture.dart';
import 'profile_layout_test.dart' show ProfileHarness;
import 'post_card_layout_test.dart' show cardPost;

void main() {
  setUpAll(() async {
    final configuration = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await configuration.readAsString())['packages'] as List;
    final root = packages.singleWhere((p) => p['name'] == 'flutter')['rootUri']
        as String;
    final sdk =
        Directory.fromUri(configuration.uri.resolve(root)).parent.parent;
    final fonts = FontLoader('D1Roboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      fonts.addFont(Future.value(ByteData.sublistView(await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes())));
    }
    await fonts.load();
  });

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('D1 Feed and raised navigation fit $width dp at $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final h = ProfileHarness();
        addTearDown(h.dispose);
        final stories = StoriesController(StoryFixture())..userId = 1;
        addTearDown(stories.dispose);
        h.postsRepo.posts = [cardPost()];
        final routes = <String?>[];
        final theme = AppTheme.lightTheme;
        await tester.pumpWidget(MaterialApp(
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'D1Roboto')),
          builder: (_, child) => MediaQuery(
              data: MediaQueryData(
                  size: Size(width, 1100),
                  textScaler: TextScaler.linear(scale)),
              child: child!),
          home: FeedScreen(
              stories: stories,
              authController: h.auth,
              postController: h.posts,
              notificationController: h.notices),
          onGenerateRoute: (settings) {
            routes.add(settings.name);
            return MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('Existing route')));
          },
        ));
        await tester.pumpAndSettle();
        final appBar = find.byType(AppBar);
        expect(tester.widget<AppBar>(appBar).centerTitle, isFalse);
        expect(tester.widget<AppBar>(appBar).scrolledUnderElevation, 0);
        expect(
            tester.widget<AppBar>(appBar).surfaceTintColor, Colors.transparent);
        expect(tester.getTopLeft(find.byType(CirviaWordmark)).dx,
            closeTo(16, .01));
        expect(find.byType(CirviaWordmark), findsOneWidget);
        final image = tester
            .widget<Image>(find.byKey(const ValueKey('cirvia-official-logo')));
        expect((image.image as AssetImage).assetName,
            'assets/branding/cirvia_logo.png');
        expect(find.text('irvia'), findsOneWidget);
        expect(find.descendant(of: appBar, matching: find.byType(IconButton)),
            findsOneWidget);
        expect(
            find.descendant(of: appBar, matching: find.byType(ProfileAvatar)),
            findsNothing);
        final badge = tester.widget<Badge>(
            find.descendant(of: appBar, matching: find.byType(Badge)));
        expect(badge.isLabelVisible, isTrue);
        expect((badge.label as Text).data, '1');
        expect(find.text('Trang chủ'), findsNothing);
        final bar = find.byType(BottomNavBar);
        final sideY =
            tester.getCenter(find.byKey(const ValueKey('main-nav-0'))).dy;
        for (final index in [0, 1, 3, 4]) {
          final item = find.byKey(ValueKey('main-nav-$index'));
          expect(tester.getCenter(item).dy, closeTo(sideY, .01));
          expect(tester.getSize(item).height, greaterThanOrEqualTo(48));
        }
        final plus = find.byKey(const ValueKey('main-nav-create'));
        expect(sideY - tester.getCenter(plus).dy, closeTo(26, .01));
        expect(tester.getSize(plus), const Size(60, 60));
        expect(
            tester.getRect(find.byKey(const ValueKey('main-nav-surface'))).top -
                tester.getRect(plus).top,
            closeTo(24, .01));
        expect(find.descendant(of: bar, matching: find.byType(Text)),
            findsNothing);
        await tester.tap(find.byKey(const ValueKey('feed-composer')));
        await tester.pumpAndSettle();
        expect(routes.last, '/create-post');
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Thêm ảnh vào bài viết'));
        await tester.pumpAndSettle();
        expect(routes.last, '/create-post');
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        await tester.tap(plus);
        await tester.pumpAndSettle();
        expect(routes.last, '/create-post');
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tạo tin'));
        await tester.pumpAndSettle();
        expect(routes.last, '/create-story');
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // T31.5 unifies the root and community themes under Cirvia's brand.
        expect(AppTheme.primaryColor, const Color(0xFF2563EB));
        expect(AppTheme.primaryColor, CommunityTheme.primaryColor);
        await tester.pumpWidget(const SizedBox.shrink());
        stories
            .clear(); // end the session-scoped rail timer before widget-test invariants
      });
    }
  }
}
