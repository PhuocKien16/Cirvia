import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cirvia_mobile/features/posts/data/dto/post_dto.dart';
import 'package:cirvia_mobile/features/posts/data/mappers/post_mapper.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_image_input.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_composer.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_media_carousel.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'post_controller_test.dart' show FakePostRepository;
import 'support/auth_session_fixture.dart' show AuthTestHarness;

const photos = [
  'https://media.test/1.png',
  'https://media.test/2.png',
  'https://media.test/3.png',
  'https://media.test/4.png',
  'https://media.test/5.png'
];

class BatchPicker extends ImagePicker {
  int count = 1;
  @override
  Future<List<XFile>> pickMultiImage(
          {double? maxWidth,
          double? maxHeight,
          int? imageQuality,
          int? limit,
          bool requestFullMetadata = true}) async =>
      List.generate(count,
          (_) => XFile(File('assets/branding/cirvia_logo.png').absolute.path));
}

class UploadFixture extends FakePostRepository {
  int uploadCalls = 0, saves = 0, failUploadAt = -1;
  bool failSave = false;
  final discarded = <String>[];
  List<String>? submitted;
  Completer<String>? pending;
  @override
  Future<String> uploadImage(File file) async {
    uploadCalls++;
    if (uploadCalls == failUploadAt) throw StateError('Không thể tải ảnh lên.');
    return pending?.future ??
        Future.value('/uploads/selected-$uploadCalls.png');
  }

  @override
  Future<void> discardUpload(String url) async {
    discarded.add(url);
  }

  @override
  Future<PostModel> createPost(
      {required String text,
      String? imageUrl,
      List<String>? imageUrls,
      String? locationName}) async {
    saves++;
    submitted = imageUrls;
    if (failSave) throw StateError('Không thể lưu bài viết.');
    return super.createPost(
        text: text,
        imageUrls: imageUrls,
        imageUrl: imageUrl,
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
    saves++;
    submitted = imageUrls;
    if (failSave) throw StateError('Không thể lưu bài viết.');
    return super.updatePost(
        id: id,
        text: text,
        imageUrls: imageUrls,
        imageUrl: imageUrl,
        locationName: locationName,
        removeImage: removeImage);
  }
}

void main() {
  void viewport(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  void noArrows(WidgetTester tester) {
    for (final icon in [
      Icons.chevron_left,
      Icons.chevron_right,
      Icons.arrow_back_ios,
      Icons.arrow_forward_ios,
      Icons.navigate_before,
      Icons.navigate_next
    ]) {
      expect(find.byIcon(icon), findsNothing);
    }
  }

  Future<void> carousel(WidgetTester tester,
      {List<String> images = photos,
      double scale = 1,
      int postId = 7,
      AuthTestHarness? auth,
      ScrollController? scroll}) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
            data: MediaQueryData(
                size: tester.view.physicalSize,
                textScaler: TextScaler.linear(scale)),
            child: Scaffold(
                body: ListView(controller: scroll, children: [
              PostMediaCarousel(
                  postId: postId,
                  imageUrls: images,
                  authController: auth?.auth),
              const SizedBox(height: 1600),
            ])))));
    await tester.pumpAndSettle();
  }

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'swipe-only carousel fits $width at $scale and keeps its height',
          (tester) async {
        viewport(tester, width);
        await carousel(tester, scale: scale);
        final frame = find.byKey(const ValueKey('media-frame-7'));
        final height = tester.getSize(frame).height;
        expect(find.text('1/5'), findsOneWidget);
        await tester.drag(find.byKey(const ValueKey('media-pages-7')),
            Offset(-width * .8, 0));
        await tester.pumpAndSettle();
        expect(find.text('2/5'), findsOneWidget);
        expect(tester.getSize(frame).height, height);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('media-dots-7')),
                matching: find.byType(Semantics)),
            findsNWidgets(5));
        noArrows(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('one image has no dots or 1/1; zero images has no frame',
      (tester) async {
    viewport(tester, 360);
    await carousel(tester, images: [photos.first]);
    expect(find.byKey(const ValueKey('media-counter-7')), findsNothing);
    expect(find.byKey(const ValueKey('media-dots-7')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('media-frame-7')));
    await tester.pumpAndSettle();
    expect(find.text('1/1'), findsNothing);
    expect(find.text('Ảnh'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await carousel(tester, images: []);
    expect(find.byKey(const ValueKey('media-frame-7')), findsNothing);
  });
  testWidgets(
      'viewer swipes, pinch zooms, and Back restores page and feed position',
      (tester) async {
    viewport(tester, 393);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await carousel(tester, scroll: scroll);
    await tester.drag(
        find.byKey(const ValueKey('media-pages-7')), const Offset(-300, 0));
    await tester.pumpAndSettle();
    final offset = scroll.offset;
    await tester.tap(find.byKey(const ValueKey('media-frame-7')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-image-viewer')), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.descendant(
                of: find.byKey(const ValueKey('viewer-counter')),
                matching: find.byType(Text)))
            .data,
        '2/5');
    await tester.drag(
        find.byKey(const ValueKey('viewer-pages')), const Offset(-310, 0));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<Text>(find.descendant(
                of: find.byKey(const ValueKey('viewer-counter')),
                matching: find.byType(Text)))
            .data,
        '3/5');
    final zoom = find.byType(InteractiveViewer).hitTestable().first;
    final center = tester.getCenter(zoom);
    final a =
        await tester.startGesture(center + const Offset(-25, 0), pointer: 1);
    final b =
        await tester.startGesture(center + const Offset(25, 0), pointer: 2);
    await a.moveTo(center + const Offset(-90, 0));
    await b.moveTo(center + const Offset(90, 0));
    await tester.pump();
    expect(
        tester
            .widget<InteractiveViewer>(zoom)
            .transformationController!
            .value
            .getMaxScaleOnAxis(),
        greaterThan(1));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    noArrows(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-image-viewer')), findsNothing);
    expect(find.text('3/5'), findsOneWidget);
    expect(scroll.offset, offset);
  });
  testWidgets(
      'vertical drags scroll feed and another post never inherits a page',
      (tester) async {
    viewport(tester, 360);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await carousel(tester, scroll: scroll);
    await tester.drag(
        find.byKey(const ValueKey('media-pages-7')), const Offset(-280, 0));
    await tester.pumpAndSettle();
    expect(find.text('2/5'), findsOneWidget);
    await tester.drag(
        find.byKey(const ValueKey('media-pages-7')), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    await carousel(tester, postId: 8, scroll: scroll);
    expect(find.text('1/5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('switching account closes viewer and hides previous media',
      (tester) async {
    final auth = AuthTestHarness();
    addTearDown(auth.dispose);
    await auth.loginA();
    viewport(tester, 360);
    await carousel(tester, auth: auth);
    await tester.tap(find.byKey(const ValueKey('media-frame-7')));
    await tester.pumpAndSettle();
    await auth.loginB();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post-image-viewer')), findsNothing);
    expect(find.byKey(const ValueKey('media-frame-7')), findsNothing);
  });
  test('DTO handles text, legacy image, sorted media and copyWith preservation',
      () {
    final base = {'id': 1, 'authorId': 2, 'text': 'Thật'};
    expect(
        PostMapper.toDomain(PostDto.fromJson(base)).orderedImageUrls, isEmpty);
    expect(
        PostMapper.toDomain(
                PostDto.fromJson({...base, 'imageUrl': photos.first}))
            .orderedImageUrls,
        [photos.first]);
    final post = PostMapper.toDomain(PostDto.fromJson({
      ...base,
      'imageUrl': photos.first,
      'media': [
        for (int i = 4; i >= 0; i--)
          {'id': i, 'type': 'IMAGE', 'url': photos[i], 'sortOrder': i}
      ]
    }));
    expect(post.orderedImageUrls, photos);
    expect(post.copyWith(isLiked: true).orderedImageUrls, photos);
  });

  Future<(UploadFixture, BatchPicker)> composer(WidgetTester tester,
      {PostModel? post, UploadFixture? repo}) async {
    final auth = AuthTestHarness();
    await auth.loginA();
    final data = repo ?? UploadFixture();
    if (post != null) data.posts = [post];
    final controller = PostController(data);
    final picker = BatchPicker();
    addTearDown(() {
      controller.dispose();
      auth.dispose();
    });
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        initialRoute: '/compose',
        routes: {
          '/': (_) => const Scaffold(body: Text('Bảng tin')),
          '/compose': (_) => PostComposer(
              authController: auth.auth,
              postController: controller,
              post: post,
              imagePicker: picker),
        }));
    await tester.pumpAndSettle();
    return (data, picker);
  }

  Future<void> pick(WidgetTester tester, BatchPicker picker, int count) async {
    picker.count = count;
    await tester.ensureVisible(find.byKey(const ValueKey('composer-image')));
    await tester.tap(find.byKey(const ValueKey('composer-image')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thư viện ảnh'));
    await tester.pumpAndSettle();
  }

  for (int count = 1; count <= 5; count++) {
    testWidgets('composer uploads exactly $count selected images',
        (tester) async {
      viewport(tester, 360);
      final (repo, picker) = await composer(tester);
      await pick(tester, picker, count);
      expect(find.text('Ảnh ($count/5)'), findsOneWidget);
      if (count == 5) {
        expect(find.byKey(const ValueKey('composer-add-photo')), findsNothing);
      }
      await tester.enterText(
          find.byKey(const ValueKey('composer-text')), 'Nội dung tiếng Việt');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('composer-submit')));
      await tester.pumpAndSettle();
      expect(repo.uploadCalls, count);
      expect(repo.saves, 1);
      expect(repo.submitted,
          [for (int i = 1; i <= count; i++) '/uploads/selected-$i.png']);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'six images are rejected explicitly without dropping or uploading extras',
      (tester) async {
    viewport(tester, 393);
    final (repo, picker) = await composer(tester);
    await pick(tester, picker, 6);
    expect(find.textContaining('Mỗi bài viết tối đa 5 ảnh.'), findsOneWidget);
    expect(find.text('Ảnh (0/5)'), findsOneWidget);
    expect(repo.uploadCalls, 0);
  });
  testWidgets(
      'partial upload failure retains typed draft and all local thumbnails',
      (tester) async {
    viewport(tester, 430);
    final repo = UploadFixture()..failUploadAt = 2;
    final (_, picker) = await composer(tester, repo: repo);
    await pick(tester, picker, 3);
    await tester.enterText(
        find.byKey(const ValueKey('composer-text')), 'Giữ nội dung và ảnh');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-submit')));
    await tester.pumpAndSettle();
    expect(repo.discarded, ['/uploads/selected-1.png']);
    expect(repo.saves, 0);
    expect(find.text('Ảnh (3/5)'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('composer-text')))
            .controller!
            .text,
        'Giữ nội dung và ảnh');
    repo.failUploadAt = -1;
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(repo.saves, 1);
    expect(repo.submitted!.length, 3);
  });
  testWidgets(
      'edit reorders retained photos, removes one, and appends a local photo',
      (tester) async {
    viewport(tester, 393);
    final original = PostModel(
        id: 9,
        authorId: 1,
        authorDisplayName: 'A',
        authorEmail: '',
        text: 'Nội dung thật',
        imageUrl: photos.first,
        imageUrls: photos.take(3).toList(),
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
    final (repo, picker) = await composer(tester, post: original);
    await pick(tester, picker, 1);
    final thumbs = find.byType(PostMediaPreview);
    await tester.ensureVisible(thumbs.first);
    await tester.pumpAndSettle();
    final first = tester.getCenter(find.text('Ảnh 1'));
    final second = tester.getCenter(find.text('Ảnh 2'));
    final drag = await tester.startGesture(second);
    await tester.pump(const Duration(milliseconds: 650));
    await drag.moveTo(Offset((first.dx + second.dx) / 2, first.dy));
    await tester.pump(const Duration(milliseconds: 250));
    await drag.moveTo(first - const Offset(14, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await drag.up();
    await tester.pumpAndSettle();
    await tester
        .ensureVisible(find.byKey(const ValueKey('composer-remove-image-2')));
    await tester.tap(find.byKey(const ValueKey('composer-remove-image-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('composer-submit')));
    await tester.pumpAndSettle();
    expect(repo.submitted, [photos[1], photos[0], '/uploads/selected-1.png']);
    expect(repo.uploadCalls, 1);
    expect(repo.saves, 1);
  });
  testWidgets(
      'edit rejects an oversized selection while retaining the original photos',
      (tester) async {
    viewport(tester, 360);
    final original = PostModel(
        id: 9,
        authorId: 1,
        authorDisplayName: 'A',
        authorEmail: '',
        text: 'Nội dung thật',
        imageUrls: photos.take(2).toList(),
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
    final (repo, picker) = await composer(tester, post: original);
    await pick(tester, picker, 4);
    expect(find.text('Ảnh (2/5)'), findsOneWidget);
    expect(find.textContaining('Bạn có thể chọn thêm 3 ảnh.'), findsOneWidget);
    expect(repo.uploadCalls, 0);
    expect(repo.saves, 0);
  });
  test('post failure cleans only newly uploaded images, never retained media',
      () async {
    final repo = UploadFixture()..failSave = true;
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    final local = File('assets/branding/cirvia_logo.png');
    final result = await controller.updatePost(id: 1, text: 'Giữ lại', images: [
      PostImageInput.remote(photos.first),
      PostImageInput.local(local),
      PostImageInput.local(local)
    ]);
    expect(result, isNull);
    expect(
        repo.discarded, ['/uploads/selected-1.png', '/uploads/selected-2.png']);
    expect(repo.submitted,
        [photos.first, '/uploads/selected-1.png', '/uploads/selected-2.png']);
    expect(controller.isCreating, isFalse);
  });
  test('double submission is coalesced during upload', () async {
    final repo = UploadFixture()..pending = Completer<String>();
    final controller = PostController(repo);
    addTearDown(controller.dispose);
    final images = [
      PostImageInput.local(File('assets/branding/cirvia_logo.png'))
    ];
    final first = controller.createPost(text: 'Một bài', images: images);
    final duplicate =
        await controller.createPost(text: 'Một bài', images: images);
    expect(duplicate, isNull);
    expect(repo.uploadCalls, 1);
    repo.pending!.complete('/uploads/finished.png');
    expect(await first, isNotNull);
    expect(repo.saves, 1);
  });
}
