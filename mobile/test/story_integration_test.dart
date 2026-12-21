import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/chat/data/chat_codec.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_story_replies_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/story_reply_card.dart';
import 'package:cirvia_mobile/features/stories/data/story_api_repository.dart';
import 'package:cirvia_mobile/features/stories/data/story_gallery.dart';
import 'package:cirvia_mobile/features/stories/domain/story_models.dart';
import 'package:cirvia_mobile/features/stories/presentation/controllers/stories_controller.dart';
import 'package:cirvia_mobile/features/stories/presentation/controllers/story_composer_controller.dart';
import 'package:cirvia_mobile/features/stories/presentation/controllers/story_viewer_controller.dart';
import 'package:cirvia_mobile/features/stories/presentation/widgets/story_rail.dart';
import 'package:cirvia_mobile/features/stories/presentation/screens/story_viewer_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/chat_fixture.dart';
import 'support/story_fixture.dart';
import 'chat_voice_test.dart' show FakePlayer;

Map<String, dynamic> messageJson(String key, String body) => {
      'id': 5,
      'conversationId': 10,
      'sequence': 5,
      'senderId': 1,
      'clientMessageId': key,
      'type': 'STORY_REPLY',
      'body': body,
      'attachment': null,
      'sharedPostId': null,
      'storyId': 9,
      'createdAt': '2026-11-20T13:00:00Z',
      'readByRecipient': false,
    };
StoriesController session(StoryFixture repo) =>
    StoriesController(repo)..userId = 1;

void main() {
  test(
      'Story and Chat content namespaces stay strict and credentials never enter URLs',
      () async {
    final api = ApiClient(client: MockClient((request) async {
      expect(request.url.path, '/api/v1/stories/9/content');
      expect(request.url.queryParameters, isEmpty);
      expect(request.headers['Authorization'], 'Bearer test-only');
      return http.Response.bytes(storyPng, 200);
    }))
      ..setAuthToken('test-only');
    expect(() => api.privateChatMedia('/stories/9/content'),
        throwsA(isA<ApiException>()));
    for (final path in [
      'https://external.invalid/x',
      '/stories/9/content?token=x',
      '/stories/../content',
      '/stories/uploads/9/content'
    ]) {
      expect(() => api.privateStoryMedia(path), throwsA(isA<ApiException>()));
    }
    expect(await api.privateStoryBytes('/stories/9/content', maxBytes: 5242880),
        storyPng);
    final repo = StoryApiRepository(api);
    final wrong = storyJson(storyDetail());
    (wrong['media'] as Map)['contentPath'] = 'https://external.invalid/secret';
    expect(() => decodeStory(wrong), throwsFormatException);
    api.clearAuthToken();
    expect(() => repo.video(storyDetail(video: true)),
        throwsA(isA<ApiException>()));
  });
  test(
      'canonical Story REST reply, batch preview and unavailable decoder preserve the approved contract',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        final j = jsonDecode(request.body) as Map;
        expect(j.keys.toSet(), {'clientMessageId', 'body'});
        return http.Response(
            jsonEncode(messageJson(
                j['clientMessageId'] as String, j['body'] as String)),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(
          jsonEncode([
            {
              'messageId': 5,
              'storyId': 9,
              'available': false,
              'story': storyJson(storyDetail())
            }
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }))
      ..setAuthToken('test-only');
    final repo = StoryApiRepository(api), key = newChatId();
    final sent = await repo.reply(9, key, 'Tiếng Việt 👩🏽‍💻');
    expect(sent.type, ChatMessageType.storyReply);
    expect(sent.storyId, 9);
    expect(sent.preview, 'Đã trả lời tin của bạn');
    expect(requests.first.url.path, '/api/v1/stories/9/replies');
    final previews = await repo.previews(10, [5]);
    expect(previews.single.story, isNull);
    expect(requests.last.url.path, '/api/v1/conversations/10/story-replies');
    expect(requests.last.url.queryParameters, {'messageIds': '5'});
    final purged = messageJson(key, 'Text remains')..['storyId'] = null;
    expect(decodeMessage(purged).body, 'Text remains');
    expect(() => decodeMessage(messageJson(key, 'x')..['attachment'] = {}),
        throwsFormatException);
    expect(() => decodeMessage(messageJson(key, 'x')..['type'] = 'TEXT'),
        throwsFormatException);
  });
  testWidgets(
      'paused progress never extends server expiry and expiry clears private media',
      (tester) async {
    final repo = StoryFixture()
          ..value = storyDetail(ttl: const Duration(seconds: 2)),
        stories = session(repo);
    var elapsed = Duration.zero;
    final c = StoryViewerController(stories, StoryViewerArgs([9]),
        elapsed: () => elapsed);
    await c.load();
    expect(c.available, isTrue);
    expect(c.image, isNotNull);
    c.pause(true);
    elapsed = const Duration(seconds: 2);
    await tester.pump(const Duration(seconds: 2));
    expect(c.available, isFalse);
    expect(c.image, isNull);
    expect(c.detail, isNull);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'late detail after a session change cannot load media or reveal an old author',
      (tester) async {
    final gate = Completer<StoryDetail>(),
        repo = StoryFixture()..getDetail = (_) => gate.future;
    final stories = session(repo),
        c = StoryViewerController(stories, StoryViewerArgs([9]));
    final loading = c.load();
    stories.clear();
    gate.complete(storyDetail());
    await loading;
    expect(c.image, isNull);
    expect(c.detail, isNull);
    expect(repo.images, 0);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'background hides media immediately and resume waits for fresh authorization',
      (tester) async {
    final repo = StoryFixture(), stories = session(repo);
    final c = StoryViewerController(stories, StoryViewerArgs([9]));
    await c.load();
    expect(c.available, isTrue);
    c.pause(true);
    c.setActive(false);
    expect(c.image, isNull);
    expect(c.available, isFalse);
    final gate = Completer<StoryDetail>();
    repo.getDetail = (_) => gate.future;
    c.setActive(true);
    expect(c.loading, isTrue);
    expect(c.image, isNull);
    gate.complete(storyDetail());
    await tester.pump();
    await tester.pump();
    expect(c.available, isTrue);
    expect(repo.details, 2);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'retry uses the same reply UUID through revalidation and locks duplicate submit',
      (tester) async {
    final repo = StoryFixture(), stories = session(repo);
    final c = StoryViewerController(stories, StoryViewerArgs([9]));
    await c.load();
    repo.sendReply =
        (_, __, ___) async => throw ApiException('test-only failure');
    expect(await c.reply('Trả lời ❤️'), isFalse);
    await c.load(restore: true);
    final gate = Completer<ChatMessage>();
    repo.sendReply = (_, __, ___) => gate.future;
    final sending = c.reply('Trả lời ❤️');
    expect(await c.reply('Trả lời ❤️'), isFalse);
    expect(repo.replyKeys.length, 2);
    expect(repo.replyKeys.first, repo.replyKeys.last);
    gate.complete(storyMessage(key: repo.replyKeys.last));
    expect(await sending, isTrue);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'a reply acknowledgement after expiry cannot restore media or report a current success',
      (tester) async {
    final repo = StoryFixture()
      ..value = storyDetail(ttl: const Duration(seconds: 1));
    final stories = session(repo);
    var elapsed = Duration.zero;
    final c = StoryViewerController(stories, StoryViewerArgs([9]),
        elapsed: () => elapsed);
    await c.load();
    final gate = Completer<ChatMessage>();
    repo.sendReply = (_, __, ___) => gate.future;
    final sent = c.reply('Trả lời ❤️');
    elapsed = const Duration(seconds: 1);
    await tester.pump(const Duration(seconds: 1));
    gate.complete(storyMessage(key: repo.replyKeys.last));
    expect(await sent, isFalse);
    expect(c.image, isNull);
    expect(c.sentConversation, isNull);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'video pauses, disposes on background and never exposes a stale initialized player',
      (tester) async {
    final repo = StoryFixture()..value = storyDetail(video: true),
        stories = session(repo);
    final player = FakePlayer();
    final c = StoryViewerController(stories, StoryViewerArgs([9]),
        videoFactory: (_) => player);
    await c.load();
    expect(c.available, isTrue);
    expect(player.value.isPlaying, isTrue);
    c.pause(true);
    await tester.pump();
    expect(player.value.isPlaying, isFalse);
    c.setActive(false);
    await tester.pump();
    expect(player.disposed, isTrue);
    expect(c.video, isNull);
    c.dispose();
    stories.dispose();
  });
  testWidgets(
      'failed seen authorization removes media and owner cannot reply to their own Story',
      (tester) async {
    final repo = StoryFixture()
          ..viewing = () async => throw ApiException('Denied'),
        stories = session(repo);
    final c = StoryViewerController(stories, StoryViewerArgs([9]));
    await c.load();
    await tester.pump();
    expect(c.image, isNull);
    expect(c.available, isFalse);
    c.dispose();
    repo.viewing = null;
    repo.value = storyDetail(owner: 1);
    final own = StoryViewerController(stories, StoryViewerArgs([9]));
    await own.load();
    expect(await own.reply('No self reply'), isFalse);
    expect(repo.replyKeys, isEmpty);
    expect(await own.delete(), isTrue);
    expect(repo.deletes, 1);
    own.dispose();
    stories.dispose();
  });
  testWidgets(
      'Story pagination appends groups and a stale session response is ignored',
      (tester) async {
    final repo = StoryFixture(), stories = session(repo);
    final author = storyDetail().author;
    repo.getFeed = (cursor) async => StoryFeed(
        repo.value.serverNow,
        StoryGroup(const StoryAuthor(1, 'Bạn', null), []),
        [
          StoryGroup(
              StoryAuthor(cursor == null ? 2 : 3, author.displayName, null),
              [StoryRef(cursor == null ? 9 : 10, repo.value.expiresAt, false)])
        ],
        cursor == null ? 'next' : null);
    await stories.load();
    await stories.load(more: true);
    expect(stories.items.map((g) => g.author.userId), [2, 3]);
    final gate = Completer<StoryFeed>();
    repo.getFeed = (_) => gate.future;
    final pending = stories.load();
    stories.clear();
    gate.complete(
        StoryFeed(repo.value.serverNow, StoryGroup(author, []), [], null));
    await pending;
    expect(stories.own, isNull);
    expect(stories.items, isEmpty);
    stories.dispose();
  });
  testWidgets(
      'composer uploads real file bytes and retries stable upload/publish keys without erasing caption',
      (tester) async {
    await tester.runAsync(() async {
      final root =
              await Directory('.dart_tool/story-tests').create(recursive: true),
          dir = await root.createTemp('composer-');
      final file = await File('${dir.path}/photo.png').writeAsBytes(storyPng),
          repo = StoryFixture();
      final bound = session(repo),
          picker = StoryPickerFixture()
            ..selected = StoryDraft(file, false, 'image/png', storyPng.length);
      final composer = StoryComposerController(bound, picker);
      try {
        await composer.pick(video: false);
        var first = true;
        repo.publishing = (_, __, ___) async {
          if (first) {
            first = false;
            throw ApiException('Lost acknowledgement');
          }
          return storyDetail(owner: 1);
        };
        expect(await composer.publish('Chú thích 👩🏽‍💻'), isFalse);
        expect(composer.draft, isNotNull);
        expect(await composer.publish('Chú thích 👩🏽‍💻'), isTrue);
        expect(repo.reserveKeys.length, 1);
        expect(repo.publishKeys[0], repo.publishKeys[1]);
        expect(repo.captions, ['Chú thích 👩🏽‍💻', 'Chú thích 👩🏽‍💻']);
        expect(picker.discarded, isNotEmpty);
      } finally {
        composer.dispose();
        bound.dispose();
        if (!dir.absolute.path
            .startsWith('${root.absolute.path}${Platform.pathSeparator}')) {
          throw StateError('Test cleanup outside workspace');
        }
        await dir.delete(recursive: true);
      }
    });
  });
  testWidgets(
      'cancel during upload returns false and a late picker result is discarded',
      (tester) async {
    await tester.runAsync(() async {
      final root =
              await Directory('.dart_tool/story-tests').create(recursive: true),
          dir = await root.createTemp('cancel-');
      final file = await File('${dir.path}/photo.png').writeAsBytes(storyPng),
          repo = StoryFixture(),
          stories = session(repo);
      final picker = StoryPickerFixture()
        ..selected = StoryDraft(file, false, 'image/png', storyPng.length);
      final composer = StoryComposerController(stories, picker);
      try {
        await composer.pick(video: false);
        final started = Completer<void>();
        repo.uploadAction = (cancelled) async {
          started.complete();
          await cancelled;
          throw ApiException('Cancelled');
        };
        final sending = composer.publish('');
        await started.future;
        composer.cancel();
        expect(await sending, isFalse);
        expect(repo.publishKeys, isEmpty);
        final gate = Completer<StoryDraft?>();
        picker.picking = () => gate.future;
        final picking = composer.pick(video: false);
        composer.cancel();
        gate.complete(picker.selected);
        await picking;
        expect(composer.draft, isNull);
        expect(picker.discarded, isNotEmpty);
      } finally {
        composer.dispose();
        stories.dispose();
        if (!dir.absolute.path
            .startsWith('${root.absolute.path}${Platform.pathSeparator}')) {
          throw StateError('Test cleanup outside workspace');
        }
        await dir.delete(recursive: true);
      }
    });
  });
  testWidgets(
      'crop creates an actual 4:5 PNG and deletes only the owned temporary copy',
      (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 64, 64),
          ui.Paint()..color = Colors.blue);
      final picture = recorder.endRecording(),
          image = await picture.toImage(64, 64);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final root =
              await Directory('.dart_tool/story-tests').create(recursive: true),
          dir = await root.createTemp('crop-');
      final source = await File('${dir.path}/source.png')
          .writeAsBytes(data!.buffer.asUint8List());
      final gallery = StoryGallery();
      StoryDraft? cropped;
      try {
        cropped = await gallery.crop(
            StoryDraft(source, false, 'image/png', await source.length()));
        final codec = await ui
                .instantiateImageCodec(await cropped.file.readAsBytes()),
            frame = await codec.getNextFrame();
        expect(
            (frame.image.width / frame.image.height - .8).abs(), lessThan(.02));
        frame.image.dispose();
        codec.dispose();
        expect(cropped.owned, isTrue);
        await gallery.discard(cropped);
        expect(await cropped.file.exists(), isFalse);
        expect(await source.exists(), isTrue);
      } finally {
        if (cropped != null) await gallery.discard(cropped);
        if (!dir.absolute.path
            .startsWith('${root.absolute.path}${Platform.pathSeparator}')) {
          throw StateError('Test cleanup outside workspace');
        }
        await dir.delete(recursive: true);
      }
    });
  });
  testWidgets(
      'Chat Story previews revalidate, preserve reply text and clear on session end',
      (tester) async {
    final backend = ChatFixture()
      ..history = (_) async => ChatMessageSlice([storyMessage()], false, null);
    final inbox = ChatInboxController(backend)..bindSession(1);
    final boundChat = ChatConversationController(10, inbox);
    await boundChat.refresh();
    final repo = StoryFixture()
      ..previewRows = [StoryReplyPreview(5, 9, storyDetail())];
    final previews = ChatStoryRepliesController(boundChat, repo);
    previews.setActive(true);
    await previews.refresh();
    expect(previews.previews[5]?.story?.id, 9);
    expect((await previews.open(5))?.ids, [9]);
    repo.getDetail = (_) async => throw ApiException('Unavailable');
    expect(await previews.open(5), isNull);
    expect(previews.previews[5], isNull);
    expect(
        boundChat.messages
            .where((m) => m.type == ChatMessageType.storyReply)
            .single
            .body,
        'Trả lời ❤️');
    inbox.clear();
    expect(previews.previews, isEmpty);
    previews.dispose();
    boundChat.dispose();
    inbox.dispose();
  });
  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 393.0]) {
      testWidgets(
          'Story Reply Card fits $width dark=$dark at 200% without a text bubble',
          (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        Widget app(StoryReplyPreview? preview) => MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: Scaffold(
                body: ChatMessageBubble(
                    message: storyMessage(),
                    mine: true,
                    read: false,
                    media: StoryReplyCard(
                        body: 'Trả lời ❤️', preview: preview, onOpen: () {}))));
        await tester.pumpWidget(app(StoryReplyPreview(5, 9, storyDetail())));
        expect(find.text('Caption test'), findsOneWidget);
        expect(find.byKey(const ValueKey('chat-text-bubble')), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(app(const StoryReplyPreview(5, 9, null)));
        expect(find.text('Caption test'), findsNothing);
        expect(find.text('Trả lời ❤️'), findsOneWidget);
        expect(find.text('Tin đã hết hạn hoặc không còn khả dụng'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets(
        'real Story rail exposes create, own and unseen friend rings in dark=$dark',
        (tester) async {
      final repo = StoryFixture(), stories = session(repo);
      final story = storyDetail();
      repo.getFeed = (_) async => StoryFeed(
          story.serverNow,
          StoryGroup(const StoryAuthor(1, 'Bạn', null),
              [StoryRef(8, story.expiresAt, true)]),
          [
            StoryGroup(story.author, [StoryRef(9, story.expiresAt, false)])
          ],
          null);
      await stories.load();
      await tester.pumpWidget(MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Scaffold(body: StoryRail(controller: stories))));
      expect(find.text('Tạo tin'), findsOneWidget);
      expect(find.text('Tin của bạn'), findsOneWidget);
      expect(find.text(story.author.displayName), findsOneWidget);
      expect(stories.items.single.unseen, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      stories.dispose();
    });
  }
  testWidgets(
      'owner menu and confirmation keep the authorized Story alive until delete commits',
      (tester) async {
    final repo = StoryFixture()..value = storyDetail(owner: 1),
        stories = session(repo);
    final c = StoryViewerController(stories, StoryViewerArgs([9]));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme, home: StoryViewerScreen(controller: c)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.available, isTrue);
    expect(find.byTooltip('Tùy chọn tin'), findsOneWidget);
    await tester.tap(find.byTooltip('Tùy chọn tin'));
    await tester.pumpAndSettle();
    expect(find.text('0 lượt xem'), findsOneWidget);
    expect(c.available, isTrue);
    await tester.tap(find.text('Xóa tin'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa tin?'), findsOneWidget);
    expect(c.available, isTrue);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 0);
    await tester.tap(find.byTooltip('Tùy chọn tin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa tin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);
    await tester.pumpWidget(const SizedBox());
    stories.dispose();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'periodic authorization preserves a focused Unicode draft and closes on revoked access',
      (tester) async {
    final repo = StoryFixture(),
        stories = session(repo),
        c = StoryViewerController(stories, StoryViewerArgs([9]));
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme, home: StoryViewerScreen(controller: c)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final input = find.byKey(const ValueKey('story-reply-input'));
    await tester.enterText(input, 'Bản nháp 👩🏽‍💻');
    await tester.pump();
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(repo.details, greaterThanOrEqualTo(2));
    expect(c.available, isTrue);
    final field = tester.widget<TextField>(input);
    expect(field.controller?.text, 'Bản nháp 👩🏽‍💻');
    expect(field.focusNode?.hasFocus, isTrue);
    repo.getDetail = (_) async => throw ApiException('Revoked');
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(c.available, isFalse);
    expect(find.byKey(const ValueKey('story-reply-input')), findsNothing);
    expect(c.image, isNull);
    await tester.pumpWidget(const SizedBox());
    stories.dispose();
    expect(tester.takeException(), isNull);
  });
}
