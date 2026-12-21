import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/screens/post_detail_screen.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'comment_controller_test.dart' show FakeCommentRepository;
import 'user_blocking_test.dart' show unauthenticatedTestController;

CommentModel comment(int id, {int? parent, int postId = 10}) => CommentModel(
    id: id,
    postId: postId,
    authorId: 2,
    authorDisplayName: 'Người bình luận có tên dài',
    text: 'Bình luận $id bằng tiếng Việt',
    parentCommentId: parent,
    isAuthor: false);
PostModel post(
        {String name = 'Nguyễn Văn Tác Giả',
        String text = 'Bài viết ngắn',
        int count = 0}) =>
    PostModel(
        id: 10,
        authorId: 9,
        authorDisplayName: name,
        authorEmail: '',
        text: text,
        likeCount: 0,
        commentCount: count,
        isLiked: false);

class DiscussionFixture extends FakeCommentRepository {
  Completer<CommentModel>? sending;
  int submissions = 0;
  bool failLoad = false, failSubmit = false;
  @override
  Future<List<CommentModel>> getComments(int postId) async {
    if (failLoad) throw ApiException('Không thể tải bình luận.');
    return super.getComments(postId);
  }

  @override
  Future<CommentModel> createComment(
      {required int postId, required String text, int? parentCommentId}) async {
    submissions++;
    if (failSubmit) throw ApiException('Không thể gửi bình luận.');
    if (sending != null) return sending!.future;
    return super.createComment(
        postId: postId, text: text, parentCommentId: parentCommentId);
  }
}

class DetailFixture extends FakePostRepository {
  ApiException? failure;
  @override
  Future<PostModel> getPostById(int id) async {
    if (failure != null) throw failure!;
    return super.getPostById(id);
  }
}

void main() {
  Future<(PostController, CommentController)> mount(WidgetTester tester,
      {PostModel? value,
      DiscussionFixture? repo,
      FakePostRepository? postRepo,
      double scale = 1,
      bool atComments = false}) async {
    final comments = CommentController(repo ?? DiscussionFixture());
    final posts = PostController(
        (postRepo ?? FakePostRepository())..posts = [value ?? post()]);
    final auth = unauthenticatedTestController();
    addTearDown(() {
      comments.dispose();
      posts.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: PostDetailScreen(
                    post: value ?? post(),
                    postController: posts,
                    commentController: comments,
                    authController: auth,
                    showComments: atComments)))));
    await tester.pumpAndSettle();
    return (posts, comments);
  }

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets(
          'title remains centered and safe with long author at $width/$scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        const name =
            'Nguyễn Thị Tác Giả Có Họ Và Tên Rất Dài Trên Cộng Đồng Cirvia';
        await mount(tester, value: post(name: name), scale: scale);
        final title = find.byKey(const ValueKey('post-detail-title'));
        final rect = tester.getRect(title);
        expect(rect.center.dx, closeTo(width / 2, .1));
        expect(rect.left, greaterThanOrEqualTo(56));
        expect(rect.right, lessThanOrEqualTo(width - 56));
        expect(tester.widget<Text>(title).data, 'Bài viết của $name');
        expect(tester.widget<Text>(title).overflow, TextOverflow.ellipsis);
        expect(find.text('Chi tiết bài viết'), findsNothing);
        expect(find.byType(PostCardWidget), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'all comments live below shared post; replies count real response and start collapsed',
      (tester) async {
    final repo = DiscussionFixture()
      ..comments = [
        for (var i = 1; i <= 6; i++) comment(i),
        comment(7, parent: 1),
        comment(8, parent: 1)
      ];
    final (_, c) = await mount(tester, repo: repo, value: post(count: 8));
    expect(find.text('Bình luận (8)'), findsOneWidget);
    expect(find.text('Bình luận 6 bằng tiếng Việt'), findsOneWidget);
    expect(find.text('Bình luận 7 bằng tiếng Việt'), findsNothing);
    await tester.ensureVisible(find.text('Xem 2 câu trả lời'));
    await tester.tap(find.text('Xem 2 câu trả lời'));
    await tester.pumpAndSettle();
    expect(find.text('Bình luận 7 bằng tiếng Việt'), findsOneWidget);
    await c.loadComments(10);
    await tester.pumpAndSettle();
    expect(find.text('Bình luận 7 bằng tiếng Việt'), findsOneWidget);
    await tester.ensureVisible(find.text('Ẩn câu trả lời'));
    await tester.tap(find.text('Ẩn câu trả lời'));
    await tester.pumpAndSettle();
    expect(find.text('Bình luận 7 bằng tiếng Việt'), findsNothing);
  });

  testWidgets(
      'comment entry and in-page action scroll to anchor without navigation or keyboard',
      (tester) async {
    final longPost = post(
        text: List.filled(24, 'Nội dung bài viết tiếng Việt dài.').join('\n'));
    await mount(tester, value: longPost, atComments: true);
    final anchor = find.byKey(const ValueKey('inline-comments-heading'));
    final composer =
        tester.getRect(find.byKey(const ValueKey('inline-comment-composer')));
    expect(tester.getRect(anchor).top, greaterThan(0));
    expect(tester.getRect(anchor).bottom, lessThan(composer.top));
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.drag(find.byKey(const ValueKey('post-detail-scroll')),
        const Offset(0, 3000));
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('comment-10'));
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
    expect(tester.getRect(anchor).bottom, lessThan(composer.top));
  });

  testWidgets(
      'one multiline composer stays above keyboard, guards double send and clears only on success',
      (tester) async {
    final repo = DiscussionFixture()..sending = Completer<CommentModel>();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(tester, repo: repo);
    await tester.enterText(find.byType(TextField), 'Nội dung\nnhiều dòng');
    await tester.pump();
    final send = find.byKey(const ValueKey('inline-comment-send'));
    await tester.tap(send);
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    expect(repo.submissions, 1);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Nội dung\nnhiều dòng');
    repo.sending!.complete(comment(20));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(
        tester
            .getRect(find.byKey(const ValueKey('inline-comment-composer')))
            .bottom,
        lessThanOrEqualTo(
            tester.view.physicalSize.height / tester.view.devicePixelRatio -
                300));
    tester.view.resetViewInsets();
  });

  testWidgets(
      'reply mode keeps the same input state and draft across header insertion/removal',
      (tester) async {
    final repo = DiscussionFixture()..comments = [comment(1)];
    await mount(tester, repo: repo);
    final input = find.byType(TextField);
    final state = tester.state(input);
    await tester.enterText(input, 'Bản nháp đang viết');
    await tester.ensureVisible(find.text('Trả lời'));
    await tester.tap(find.text('Trả lời'));
    await tester.pumpAndSettle();
    expect(identical(tester.state(input), state), isTrue);
    expect(
        tester.widget<TextField>(input).controller!.text, 'Bản nháp đang viết');
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    final border = tester.widget<TextField>(input).decoration!.focusedBorder!;
    expect(border.borderSide.color, CommunityTheme.primaryColor);
    await tester.tap(find.byTooltip('Hủy trả lời'));
    await tester.pumpAndSettle();
    expect(identical(tester.state(input), state), isTrue);
    expect(
        tester.widget<TextField>(input).controller!.text, 'Bản nháp đang viết');
  });

  testWidgets(
      'failed send retains draft; actual comment error has retry; foreign post comments stay hidden',
      (tester) async {
    final repo = DiscussionFixture()..failLoad = true;
    await mount(tester, repo: repo);
    expect(find.textContaining('Không thể tải bình luận.'), findsOneWidget);
    repo.failLoad = false;
    repo.comments = [comment(99, postId: 11)];
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bình luận 99 bằng tiếng Việt'), findsNothing);
    expect(find.text('Chưa có bình luận nào'), findsOneWidget);
    repo.failSubmit = true;
    await tester.enterText(find.byType(TextField), 'Giữ lại bản nháp');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('inline-comment-send')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Giữ lại bản nháp');
    expect(repo.submissions, 1);
  });

  testWidgets('a denied post stays hidden during a failed resume refresh',
      (tester) async {
    final repo = DetailFixture();
    await mount(tester, postRepo: repo);
    repo.failure = ApiException('Không tìm thấy bài viết.', statusCode: 404);
    await tester.drag(
        find.byKey(const ValueKey('post-detail-scroll')), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(PostCardWidget), findsNothing);
    repo.failure = ApiException('Không thể kết nối.');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(PostCardWidget), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('post-detail-title')))
            .data,
        'Bài viết');
  });
}
