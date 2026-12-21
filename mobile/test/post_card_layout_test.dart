import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/domain/models/bookmark_state.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/saved_posts_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_interaction_bar.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'saved_posts_test.dart' show SavedFixture;

// Controlled data stays in tests; native screenshots use the running API.
PostModel cardPost({String? text, bool image = false, bool eligible = true}) =>
    PostModel(
      id: 14,
      authorId: 2,
      authorDisplayName: 'Nguyễn Hoàng Phương Anh và tên hiển thị rất dài',
      authorEmail: '',
      text: text ?? 'Một ngày vui.',
      imageUrl: image ? 'https://images.cirvia.test/post.png' : null,
      locationName: image
          ? 'Thư viện trường đại học, khu học tập và sinh hoạt sinh viên'
          : null,
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      likeCount: 27,
      commentCount: 8,
      isLiked: false,
      canSave: eligible,
    );

class ImageClient extends Fake implements HttpClient {
  final Uint8List bytes;
  ImageClient(this.bytes);
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => ImageRequest(bytes);
}

class ImageRequest extends Fake implements HttpClientRequest {
  final Uint8List bytes;
  ImageRequest(this.bytes);
  @override
  Future<HttpClientResponse> close() async => ImageResponse(bytes);
}

class ImageResponse extends Stream<List<int>> implements HttpClientResponse {
  final Uint8List bytes;
  ImageResponse(this.bytes);
  @override
  int get statusCode => HttpStatus.ok;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(bytes).listen(onData,
          onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void viewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

ThemeData testTheme() {
  final theme = AppTheme.lightTheme;
  return theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'PostCardTestRoboto'));
}

void expectBalancedActions(WidgetTester tester, Finder bar) {
  final buttons = find.descendant(of: bar, matching: find.byType(TextButton));
  expect(buttons, findsNWidgets(4));
  final labels = buttons
      .evaluate()
      .map((element) => find
          .descendant(
              of: find.byWidget(element.widget), matching: find.byType(Text))
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .single)
      .toList();
  expect(labels, ['Thích', 'Bình luận', 'Lưu', 'Chia sẻ']);
  final first = tester.getRect(buttons.first);
  for (final button in buttons.evaluate()) {
    final rect = tester.getRect(find.byWidget(button.widget));
    expect(rect.width, closeTo(first.width, .01));
    expect(rect.height, closeTo(first.height, .01));
    expect(rect.top, first.top);
    expect(rect.width, greaterThanOrEqualTo(48));
    expect(rect.height, closeTo(48, .001));
    final content = find.descendant(
        of: find.byWidget(button.widget), matching: find.byType(Row));
    expect(content, findsOneWidget);
    final icons = find.descendant(of: content, matching: find.byType(Icon));
    final icon = icons.evaluate().isNotEmpty
        ? icons
        : find.descendant(
            of: content, matching: find.byType(CircularProgressIndicator));
    final label = find.descendant(of: content, matching: find.byType(Text));
    expect(tester.getRect(icon).right, lessThan(tester.getRect(label).left));
    expect(tester.getCenter(icon).dy, closeTo(tester.getCenter(label).dy, 1));
  }
}

void main() {
  late Uint8List imageBytes;
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await config.readAsString())['packages'] as List;
    final root = packages.singleWhere((p) => p['name'] == 'flutter')['rootUri'];
    final sdk =
        Directory.fromUri(config.uri.resolve(root as String)).parent.parent;
    final fonts = FontLoader('PostCardTestRoboto');
    for (final file in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      fonts.addFont(Future.value(ByteData.sublistView(await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$file'))
          .readAsBytes())));
    }
    await fonts.load();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(AppTheme.mintBackground, BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(40, 30);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    imageBytes = png!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
  });

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('short/long/image cards fit $width dp at $scale text scale',
          (tester) async {
        viewport(tester, width);
        final saved = SavedPostsController(SavedFixture());
        addTearDown(saved.dispose);
        debugNetworkImageHttpClientProvider = () => ImageClient(imageBytes);
        try {
          double? shortHeight;
          for (final post in [
            cardPost(),
            cardPost(
                text: List.filled(8,
                        'Tiếng Việt có dấu: học tập, kết nối và chia sẻ cùng bạn bè.')
                    .join('\n')),
            cardPost(image: true),
            cardPost(text: '', image: true),
          ]) {
            await tester.pumpWidget(MaterialApp(
              theme: testTheme(),
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: PostCardWidget(
                      post: post,
                      bookmarkController: saved,
                      onLikeTap: () {},
                      onCommentTap: () {},
                      onPostTap: () {},
                    ),
                  ),
                ),
              ),
            ));
            await tester.runAsync(() async {
              await precacheImage(
                  const NetworkImage('https://images.cirvia.test/post.png'),
                  tester.element(find.byType(PostCardWidget)));
            });
            await tester.pumpAndSettle();
            final height = tester.getSize(find.byType(PostCardWidget)).height;
            shortHeight ??= height;
            if (post.text.length > 100) {
              expect(height, greaterThan(shortHeight));
            }
            if (scale == 1 &&
                post.text == 'Một ngày vui.' &&
                post.imageUrl == null) {
              expect(height, lessThan(260));
            }
            expectBalancedActions(tester, find.byType(PostInteractionBar));
            final likes = tester.getRect(find.text('27 lượt thích'));
            final comments = tester.getRect(find.text('8 bình luận'));
            expect(likes.top, comments.top);
            if (post.imageUrl != null) {
              expect(find.byType(Image), findsOneWidget);
              expect(find.byIcon(Icons.broken_image), findsNothing);
              expect(tester.getSize(find.byType(Image)).height, 220);
            }
            expect(tester.takeException(), isNull);
          }
        } finally {
          debugNetworkImageHttpClientProvider = null;
        }
      });
    }
  }

  testWidgets(
      'Like and comment callbacks, post navigation, menu and Share retain behavior',
      (tester) async {
    viewport(tester, 360);
    final repository = FakePostRepository()..posts = [cardPost()];
    final posts = PostController(repository);
    addTearDown(posts.dispose);
    await posts.loadFeed();
    var edits = 0;
    final routes = <RouteSettings>[];
    await tester.pumpWidget(MaterialApp(
      theme: testTheme(),
      onGenerateRoute: (settings) {
        routes.add(settings);
        return MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Route')));
      },
      home: Scaffold(
          body: ListenableBuilder(
        listenable: posts,
        builder: (context, _) {
          final post = posts.posts.single;
          return PostCardWidget(
            post: post,
            currentUserId: post.authorId,
            onEditTap: () => edits++,
            onLikeTap: () => posts.toggleLike(post),
            onCommentTap: () =>
                Navigator.of(context).pushNamed('/comments', arguments: post),
            onPostTap: () => Navigator.of(context)
                .pushNamed('/post-detail', arguments: post),
          );
        },
      )),
    ));
    await tester.tap(find.text('Thích'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.text('28 lượt thích'), findsOneWidget);
    final like =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Thích'));
    expect(
        like.style!.foregroundColor!.resolve({}), CommunityTheme.primaryColor);
    await tester.tap(find.text('Thích'));
    await tester.pumpAndSettle();
    expect(find.text('27 lượt thích'), findsOneWidget);
    await tester.tap(find.text('Bình luận'));
    await tester.pumpAndSettle();
    expect(routes.last.name, '/comments');
    expect((routes.last.arguments as PostModel).id, 14);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chia sẻ'));
    await tester.pumpAndSettle();
    expect(find.text('Tính năng chia sẻ đang được phát triển'), findsOneWidget);
    await tester.tap(find.byTooltip('Tùy chọn bài viết'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chỉnh sửa bài viết'));
    await tester.pumpAndSettle();
    expect(edits, 1);
    await tester.tap(find.text('Một ngày vui.'));
    await tester.pumpAndSettle();
    expect(routes.last.name, '/post-detail');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'bookmark keeps four columns while pending, coalesces taps and shows errors',
      (tester) async {
    viewport(tester, 360);
    final repository = SavedFixture();
    final pending = Completer<BookmarkState>();
    repository.write = (_, __) => pending.future;
    final saved = SavedPostsController(repository);
    addTearDown(saved.dispose);
    final post = cardPost();
    await tester.pumpWidget(MaterialApp(
      theme: testTheme(),
      home: Scaffold(
          body: Column(children: [
        PostCardWidget(
            post: post,
            bookmarkController: saved,
            onLikeTap: () {},
            onCommentTap: () {},
            onPostTap: () {}),
        Padding(
            padding: const EdgeInsets.all(16),
            child: PostInteractionBar(
                post: post,
                savedPosts: saved,
                onLike: () {},
                onComment: () {})),
      ])),
    ));
    await tester.tap(find.byTooltip('Lưu bài viết').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Lưu bài viết').last);
    expect(repository.writes, 1);
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    for (final bar in find.byType(PostInteractionBar).evaluate()) {
      expectBalancedActions(tester, find.byWidget(bar.widget));
    }
    pending.complete(
        const BookmarkState(postId: 14, isSaved: true, canSave: true));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bỏ lưu bài viết'), findsNWidgets(2));
    expect(find.byTooltip('Bỏ lưu bài viết'), findsNWidgets(2));
    repository.write = (_, __) async =>
        throw ApiException('Lỗi lưu từ máy chủ', statusCode: 500);
    repository.read =
        (id) async => BookmarkState(postId: id, isSaved: true, canSave: true);
    await tester.tap(find.byTooltip('Bỏ lưu bài viết').first);
    await tester.pumpAndSettle();
    expect(find.text('Lỗi lưu từ máy chủ'), findsOneWidget);
    expect(find.byTooltip('Bỏ lưu bài viết'), findsNWidgets(2));
    expect(repository.writes, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unavailable bookmark keeps its labeled column disabled',
      (tester) async {
    viewport(tester, 360);
    final repository = SavedFixture();
    final saved = SavedPostsController(repository);
    addTearDown(saved.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: testTheme(),
        home: Scaffold(
          body: PostCardWidget(
              post: cardPost(eligible: false),
              bookmarkController: saved,
              onLikeTap: () {},
              onCommentTap: () {},
              onPostTap: () {}),
        )));
    expectBalancedActions(tester, find.byType(PostInteractionBar));
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Lưu'))
            .onPressed,
        isNull);
    await tester.tap(find.text('Lưu'));
    expect(repository.writes, 0);
    expect(tester.takeException(), isNull);
  });
}
