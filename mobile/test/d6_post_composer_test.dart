import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_composer.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'support/auth_session_fixture.dart' show AuthTestHarness;

const original = PostModel(
    id: 8,
    authorId: 1,
    authorDisplayName: 'Người dùng A',
    authorEmail: '',
    text: 'Nội dung thật đã tải',
    imageUrl: '/uploads/original.png',
    locationName: 'Đà Nẵng',
    likeCount: 7,
    commentCount: 4,
    isLiked: true);

class ComposerRepo extends FakePostRepository {
  int creates = 0, updates = 0, uploads = 0;
  bool fail = false, removed = false;
  String? sentImage, sentLocation;
  Completer<PostModel>? pending;
  @override
  Future<String> uploadImage(File file) async {
    uploads++;
    return '/uploads/selected.png';
  }

  @override
  Future<PostModel> createPost(
      {required String text,
      String? imageUrl,
      List<String>? imageUrls,
      String? locationName}) async {
    creates++;
    sentImage = imageUrls == null ? imageUrl : imageUrls.firstOrNull;
    sentLocation = locationName;
    if (fail) throw ApiException('Không thể lưu lúc này.');
    if (pending != null) return pending!.future;
    return super.createPost(
        text: text,
        imageUrl: imageUrl,
        imageUrls: imageUrls,
        locationName: locationName);
  }

  @override
  Future<PostModel> updatePost(
      {required int id,
      required String text,
      String? imageUrl,
      List<String>? imageUrls,
      String? locationName,
      bool removeImage = false}) async {
    updates++;
    sentImage = imageUrls == null ? imageUrl : imageUrls.firstOrNull;
    sentLocation = locationName;
    removed = removeImage || imageUrls?.isEmpty == true;
    if (fail) throw ApiException('Không thể lưu lúc này.');
    return super.updatePost(
        id: id,
        text: text,
        imageUrl: imageUrl,
        imageUrls: imageUrls,
        locationName: locationName,
        removeImage: removeImage);
  }
}

class PickerFixture extends ImagePicker {
  String? path;
  bool fail = false;
  int calls = 0;
  @override
  Future<List<XFile>> pickMultiImage(
      {double? maxWidth,
      double? maxHeight,
      int? imageQuality,
      int? limit,
      bool requestFullMetadata = true}) async {
    final image = await pickImage(source: ImageSource.gallery);
    return [if (image != null) image];
  }

  @override
  Future<XFile?> pickImage(
      {required ImageSource source,
      double? maxWidth,
      double? maxHeight,
      int? imageQuality,
      CameraDevice preferredCameraDevice = CameraDevice.rear,
      bool requestFullMetadata = true}) async {
    calls++;
    if (fail) throw Exception('Permission denied');
    return path == null ? null : XFile(path!);
  }
}

void main() {
  final field = find.byKey(const ValueKey('composer-text'));
  final send = find.byKey(const ValueKey('composer-submit'));
  Future<(ComposerRepo, AuthTestHarness)> mount(WidgetTester tester,
      {bool edit = false,
      double scale = 1,
      ComposerRepo? repo,
      ImagePicker? picker}) async {
    final auth = AuthTestHarness();
    await auth.loginA();
    final data = repo ?? ComposerRepo();
    data.posts = [original];
    final controller = PostController(data);
    addTearDown(() {
      controller.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (context) => MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                    textScaler: TextScaler.linear(scale)),
                                child: PostComposer(
                                    authController: auth.auth,
                                    postController: controller,
                                    post: edit ? original : null,
                                    imagePicker: picker)))),
                    child: const Text('Mở composer'))))));
    await tester.tap(find.text('Mở composer'));
    await tester.pumpAndSettle();
    return (data, auth);
  }

  Future<void> enter(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pump();
  }

  bool enabled(WidgetTester tester) =>
      tester.widget<FilledButton>(send).onPressed != null;
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final edit in [false, true]) {
        testWidgets(
            'D6 ${edit ? 'Edit' : 'Create'} centered header at $width / $scale',
            (tester) async {
          tester.view.physicalSize = Size(width, 1100);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          await mount(tester, edit: edit, scale: scale);
          final title = find.byKey(const ValueKey('composer-title'));
          expect(tester.getRect(title).center.dx, closeTo(width / 2, .1));
          expect(tester.getRect(title).right,
              lessThanOrEqualTo(tester.getRect(send).left));
          expect(tester.widget<Text>(title).data,
              edit ? 'Chỉnh sửa bài viết' : 'Tạo bài viết');
          expect(find.text('Người dùng A'), findsOneWidget);
          expect(find.text('Video'), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
  testWidgets('validation reflects required text and real 3000 UTF-16 limit',
      (tester) async {
    final (repo, _) = await mount(tester);
    expect(enabled(tester), isFalse);
    await enter(tester, '  ');
    expect(enabled(tester), isFalse);
    await enter(tester, 'A' * 3001);
    expect(enabled(tester), isFalse);
    expect(find.text('3001/3000'), findsOneWidget);
    await enter(tester, '😀' * 1500);
    expect(enabled(tester), isTrue);
    expect(find.text('3000/3000'), findsOneWidget);
    await enter(tester, '😀' * 1501);
    expect(enabled(tester), isFalse);
    expect(repo.creates, 0);
  });
  testWidgets(
      'untouched exits without dialog; edits require discard and can continue',
      (tester) async {
    await mount(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsNothing);
    await tester.tap(find.text('Mở composer'));
    await tester.pumpAndSettle();
    await enter(tester, 'Bản nháp tiếng Việt');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    expect(
        Theme.of(tester.element(find.text('Bỏ thay đổi?'))).colorScheme.primary,
        CommunityTheme.primaryColor);
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
        CommunityTheme.surfaceColor);
    await tester.tap(find.text('Tiếp tục chỉnh sửa'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text,
        'Bản nháp tiếng Việt');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('composer-discard')));
    await tester.pumpAndSettle();
    expect(find.byType(PostComposer), findsNothing);
  });
  testWidgets(
      'submit waits for confirmed result, keeps button geometry, rejects duplicates and skips discard',
      (tester) async {
    final repo = ComposerRepo()..pending = Completer<PostModel>();
    await mount(tester, repo: repo);
    await enter(tester, 'Nội dung gửi');
    final rect = tester.getRect(send);
    await tester.tap(send);
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    expect(repo.creates, 1);
    expect(enabled(tester), isFalse);
    expect(tester.getRect(send), rect);
    expect(find.byType(PostComposer), findsOneWidget);
    repo.pending!.complete(original);
    await tester.pumpAndSettle();
    expect(find.byType(PostComposer), findsNothing);
    expect(find.text('Bỏ thay đổi?'), findsNothing);
  });
  testWidgets('server failure retains text and location with working retry',
      (tester) async {
    final repo = ComposerRepo()..fail = true;
    await mount(tester, repo: repo);
    await enter(tester, 'Giữ nguyên nội dung');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text,
        'Giữ nguyên nội dung');
    expect(find.textContaining('Không thể lưu lúc này.'), findsOneWidget);
    expect(repo.creates, 1);
    repo.fail = false;
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(repo.creates, 2);
    expect(find.byType(PostComposer), findsNothing);
  });
  testWidgets(
      'edit preserves real image, location, ID, author and counts; no untouched discard',
      (tester) async {
    final (repo, _) = await mount(tester, edit: true);
    expect(tester.widget<TextField>(field).controller!.text, original.text);
    expect(find.byType(PostMediaPreview), findsOneWidget);
    await enter(tester, 'Nội dung đã sửa');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.sentImage, original.imageUrl);
    expect(repo.sentLocation, original.locationName);
    expect(repo.removed, isFalse);
    expect(repo.posts.single.id, original.id);
    expect(repo.posts.single.authorId, original.authorId);
    expect(repo.posts.single.commentCount, 4);
    expect(repo.posts.single.likeCount, 7);
  });
  testWidgets('gỡ ảnh affects payload only after save and preserves text',
      (tester) async {
    final (repo, _) = await mount(tester, edit: true);
    final remove = find.byKey(const ValueKey('composer-remove-image'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(repo.updates, 0);
    expect(find.byType(PostMediaPreview), findsNothing);
    expect(tester.widget<TextField>(field).controller!.text, original.text);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.removed, isTrue);
    expect(repo.posts.single.imageUrl, isNull);
  });
  testWidgets(
      'gallery cancel retains remote image; real picker errors are recoverable',
      (tester) async {
    final picker = PickerFixture();
    final (repo, _) = await mount(tester, edit: true, picker: picker);
    final image = find.byKey(const ValueKey('composer-image'));
    await tester.ensureVisible(image);
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(
        Theme.of(tester.element(find.text('Thư viện ảnh'))).colorScheme.primary,
        CommunityTheme.primaryColor);
    await tester.tap(find.text('Thư viện ảnh'));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(find.byType(PostMediaPreview), findsOneWidget);
    picker.fail = true;
    await tester.tap(image);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thư viện ảnh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không thể chọn ảnh.'), findsOneWidget);
    expect(find.byType(PostMediaPreview), findsOneWidget);
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Thư viện ảnh'), findsOneWidget);
    expect(repo.updates, 0);
  });
  testWidgets('switching account hides the old draft and disables submit',
      (tester) async {
    final (repo, auth) = await mount(tester);
    await enter(tester, 'Nội dung riêng của A');
    await auth.loginB();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-text')), findsNothing);
    expect(enabled(tester), isFalse);
    expect(repo.creates, 0);
  });

  testWidgets(
      'selected local image survives failed upload/post and replacement uses the existing contract',
      (tester) async {
    final picker = PickerFixture()
      ..path = File('assets/branding/cirvia_logo.png').absolute.path;
    final repo = ComposerRepo()..fail = true;
    await mount(tester, edit: true, repo: repo, picker: picker);
    await tester
        .ensureVisible(find.byKey(const ValueKey('composer-remove-image')));
    await tester.tap(find.byKey(const ValueKey('composer-remove-image')));
    await tester.pumpAndSettle();
    final pick = find.byKey(const ValueKey('composer-image'));
    await tester.ensureVisible(pick);
    await tester.tap(pick);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thư viện ảnh'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<PostMediaPreview>(find.byType(PostMediaPreview))
            .file!
            .path,
        picker.path);
    expect(repo.uploads, 0);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.uploads, 1);
    expect(repo.updates, 1);
    expect(find.byType(PostMediaPreview), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, original.text);
    repo.fail = false;
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.updates, 2);
    expect(repo.sentImage, '/uploads/selected.png');
    expect(repo.removed, isFalse);
  });

  testWidgets('another author cannot edit even through direct navigation',
      (tester) async {
    final auth = AuthTestHarness();
    await auth.loginB();
    final repo = ComposerRepo()..posts = [original];
    final posts = PostController(repo);
    addTearDown(() {
      posts.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        home: PostComposer(
            post: original, authController: auth.auth, postController: posts)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-text')), findsNothing);
    expect(enabled(tester), isFalse);
    expect(repo.updates, 0);
  });
}
