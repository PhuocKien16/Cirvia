import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/core/config/app_config.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/chat/data/chat_realtime_client.dart';
import 'package:cirvia_mobile/features/chat/data/repositories/chat_api_repository.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/stories/data/story_api_repository.dart';
import 'package:cirvia_mobile/features/stories/domain/story_models.dart';
import 'support/story_fixture.dart' show storyPng;

Future<void> waitInbox(ChatInboxController inbox, bool Function() ready) async {
  if (ready()) return;
  final done = Completer<void>();
  void changed() {
    if (!done.isCompleted && ready()) done.complete();
  }

  inbox.addListener(changed);
  try {
    changed();
    await done.future.timeout(const Duration(seconds: 12));
  } finally {
    inbox.removeListener(changed);
  }
}

void main() {
  test(
      'real Flutter repositories and WebSocket interoperate with isolated Story REST, media, unread and expiry privacy',
      () async {
    final configPath = Platform.environment['T317_LIVE_FIXTURE'];
    if (configPath == null) {
      throw StateError('Explicit isolated live fixture required');
    }
    final fixture = jsonDecode(await File(configPath).readAsString()) as Map;
    final endpoint = Uri.parse(AppConfig.apiBaseUrl);
    if (fixture['isolated'] != true ||
        endpoint.host != '127.0.0.1' ||
        endpoint.scheme != 'http' ||
        endpoint.port != fixture['port'] ||
        endpoint.path != '/api/v1') {
      throw StateError('Only the isolated loopback test server is permitted');
    }
    final transports = List.generate(3, (_) => http.Client()),
        clients = transports.map((c) => ApiClient(client: c)).toList();
    final actors = fixture['actors'] as List;
    final root =
            await Directory('.dart_tool/story-tests').create(recursive: true),
        dir = await root.createTemp('live-');
    ChatInboxController? inbox;
    try {
      for (var i = 0; i < 3; i++) {
        final login = await clients[i].post('/auth/login', body: {
          'email': (actors[i] as Map)['email'],
          'password': 'StoryLiveFixture@2026!'
        });
        clients[i].setAuthToken((login as Map)['token'] as String);
      }
      final a = clients[0],
          b = clients[1],
          c = clients[2],
          aId = (actors[0] as Map)['id'] as int,
          bId = (actors[1] as Map)['id'] as int;
      final invite =
          await a.post('/friends/requests', body: {'receiverId': bId}) as Map;
      await b.post('/friends/requests/${invite['requestId']}/accept',
          body: {'version': invite['version']});
      final repoA = StoryApiRepository(a),
          repoB = StoryApiRepository(b),
          repoC = StoryApiRepository(c);
      final photo = await File('${dir.path}/photo.png').writeAsBytes(storyPng),
          draft = StoryDraft(photo, false, 'image/png', storyPng.length);
      final reserve = await repoA.reserve(draft, newChatId());
      var progress = 0;
      final upload = await repoA.upload(
          reserve.id,
          draft,
          sha256.convert(storyPng).toString(),
          Completer<void>().future,
          (sent, total) => progress = sent);
      expect(upload.status, 'READY');
      expect(progress, storyPng.length);
      final story = await repoA.publish(
          upload.id, newChatId(), 'Story live Tiếng Việt 👩🏽‍💻');
      expect(story.author.userId, aId);
      expect(story.expiresAt.difference(story.createdAt),
          const Duration(hours: 24));
      expect((await repoB.feed()).items.any((g) => g.author.userId == aId),
          isTrue);
      expect(await repoB.image(await repoB.detail(story.id)), storyPng);
      await repoB.seen(story.id);
      expect((await repoA.detail(story.id)).seenCount, 1);
      await expectLater(repoC.detail(story.id), throwsA(isA<ApiException>()));
      await expectLater(repoC.image(story), throwsA(isA<ApiException>()));
      final live = ChatRealtimeClient(
          tokenProvider: a.tokenForAuthenticatedTransport,
          verifySession: () async {
            await a.get('/auth/me');
          });
      inbox = ChatInboxController(ChatApiRepository(a), realtime: live)
        ..bindSession(aId);
      await waitInbox(inbox, () => inbox!.realtimeAvailable);
      final key = newChatId(),
          reply = await repoB.reply(story.id, key, 'Trả lời live 👨‍👩‍👧‍👦');
      expect(reply.senderId, bId);
      expect(reply.type, ChatMessageType.storyReply);
      expect(reply.storyId, story.id);
      final authorInbox = inbox;
      await waitInbox(
          authorInbox,
          () => authorInbox.items.any((item) =>
              item.id == reply.conversationId && item.unreadCount == 1));
      expect((await repoB.reply(story.id, key, 'Trả lời live 👨‍👩‍👧‍👦')).id,
          reply.id);
      final chat = ChatApiRepository(a);
      final history = await chat.messages(reply.conversationId);
      expect(history.content.single.id, reply.id);
      expect(history.content.single.body, 'Trả lời live 👨‍👩‍👧‍👦');
      final preview =
          (await repoB.previews(reply.conversationId, [reply.id])).single;
      expect(preview.story?.id, story.id);
      await chat.read(reply.conversationId, reply.id);
      await waitInbox(
          authorInbox,
          () => authorInbox.items.any((item) =>
              item.id == reply.conversationId && item.unreadCount == 0));
      await repoA.delete(story.id);
      expect(
          (await repoB.previews(reply.conversationId, [reply.id])).single.story,
          isNull);
      await expectLater(repoB.image(story), throwsA(isA<ApiException>()));
      expect((await chat.messages(reply.conversationId)).content.single.body,
          'Trả lời live 👨‍👩‍👧‍👦');
      await expectLater(ChatApiRepository(c).messages(reply.conversationId),
          throwsA(isA<ApiException>()));
      final second = await repoA.reserve(draft, newChatId());
      await repoA.upload(second.id, draft, sha256.convert(storyPng).toString(),
          Completer<void>().future, (_, __) {});
      final blockedStory = await repoA.publish(second.id, newChatId(), null);
      await b.post('/users/$aId/block');
      await expectLater(
          repoB.detail(blockedStory.id), throwsA(isA<ApiException>()));
      await expectLater(repoB.reply(blockedStory.id, newChatId(), 'Denied'),
          throwsA(isA<ApiException>()));
    } finally {
      inbox?.dispose();
      for (final transport in transports) {
        transport.close();
      }
      if (!dir.absolute.path
          .startsWith('${root.absolute.path}${Platform.pathSeparator}')) {
        throw StateError('Test cleanup outside workspace');
      }
      await dir.delete(recursive: true);
    }
  },
      skip: !const bool.fromEnvironment('T317_LIVE_TEST'),
      timeout: const Timeout(Duration(minutes: 2)));
}
