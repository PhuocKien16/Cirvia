import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:video_player/video_player.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/chat/data/chat_codec.dart';
import 'package:cirvia_mobile/features/chat/data/native/android_voice_recorder.dart';
import 'package:cirvia_mobile/features/chat/data/repositories/chat_api_repository.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/voice_recorder.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_audio_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_media_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_voice_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_audio_card.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'chat_media_test.dart' show MediaFixture;
import 'support/chat_fixture.dart';

const audio = ChatAttachment(
    id: 8,
    type: ChatMessageType.audio,
    mimeType: 'audio/mp4',
    contentPath: '/api/v1/conversations/10/attachments/8/content',
    sizeBytes: 12,
    width: null,
    height: null,
    durationMs: 1000);
Map<String, dynamic> audioJson() => {
      'id': 8,
      'type': 'AUDIO',
      'mimeType': 'audio/mp4',
      'sizeBytes': 12,
      'width': null,
      'height': null,
      'durationMs': 1000,
      'rotationDegrees': null,
      'contentPath': '/api/v1/conversations/10/attachments/8/content'
    };

class AudioMedia extends MediaFixture {
  int metadataReads = 0;
  Completer<ChatUpload>? waitingMetadata;
  @override
  Future<ChatUpload> metadata(int id, int aid) async {
    metadataReads++;
    if (waitingMetadata != null) return await waitingMetadata!.future;
    return ChatUpload(aid, id, status, audio);
  }
}

class VoiceChat extends ChatFixture {
  bool fail = false;
  Completer<ChatMessage>? gate;
  final types = <ChatMessageType>[];
  @override
  Future<ChatMessage> send(int id,
      {required String clientMessageId,
      required ChatMessageType type,
      String? body,
      int? attachmentId}) async {
    keys.add(clientMessageId);
    types.add(type);
    if (gate != null) return gate!.future;
    if (fail) throw ApiException('Offline', code: 'NETWORK_TIMEOUT');
    return ChatMessage(
        id: 2,
        conversationId: id,
        sequence: 2,
        senderId: 1,
        clientMessageId: clientMessageId,
        type: type,
        attachment: audio,
        createdAt: chatEpoch,
        readByRecipient: false);
  }
}

class FakeRecorder implements VoiceRecorder {
  final Directory directory;
  FakeRecorder(this.directory);
  VoicePermission permission = VoicePermission.granted;
  Completer<VoicePermission>? waitingPermission;
  Completer<VoiceClip>? waitingStop;
  final events = StreamController<VoiceClip>.broadcast();
  int permissions = 0, starts = 0, cancels = 0, settings = 0;
  int milliseconds = 1000, declaredBytes = 12;
  File? file;
  @override
  Stream<VoiceClip> get completed => events.stream;
  @override
  Future<VoicePermission> requestPermission() async {
    permissions++;
    if (waitingPermission != null) return await waitingPermission!.future;
    return permission;
  }

  @override
  Future<File> start() async {
    starts++;
    file = await File('${directory.path}/voice-$starts.m4a')
        .writeAsBytes(List.filled(12, 0));
    return file!;
  }

  VoiceClip get clip => VoiceClip(file!, milliseconds, declaredBytes);
  @override
  Future<VoiceClip> stop() async {
    if (waitingStop != null) return await waitingStop!.future;
    return clip;
  }

  @override
  Future<void> cancel() async {
    cancels++;
  }

  @override
  Future<void> delete(File f) async {
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> openSettings() async {
    settings++;
  }
}

class FakePlayer extends VideoPlayerController {
  bool disposed = false;
  FakePlayer() : super.file(File('test-player-only.m4a'));
  @override
  Future<void> initialize() async {
    value = const VideoPlayerValue(
        duration: Duration(seconds: 1), size: Size.zero, isInitialized: true);
  }

  @override
  Future<void> play() async {
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    if (!disposed) value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration position) async {
    value = value.copyWith(position: position);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}

class VoiceHarness {
  final repo = VoiceChat(), files = AudioMedia();
  late final FakeRecorder recorder;
  late final ChatInboxController inbox;
  late final ChatConversationController chat;
  late final ChatMediaController media;
  late final ChatVoiceController voice;
  VoiceHarness(Directory directory) {
    recorder = FakeRecorder(directory);
    inbox = ChatInboxController(repo)..bindSession(1);
    chat = ChatConversationController(10, inbox);
    media = ChatMediaController(chat, files);
    voice = ChatVoiceController(media, recorder,
        previewFactory: (file) => ChatAudioController(media,
            localFile: file, localPlayerFactory: (_) => FakePlayer()));
  }
  Future<void> ready() async {
    await inbox.refresh();
    await chat.refresh();
  }

  Future<void> dispose() async {
    await voice.cancel();
    voice.dispose();
    media.dispose();
    chat.dispose();
    inbox.dispose();
    await recorder.events.close();
  }

  Widget app(bool dark) => MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!),
      home: ChatConversationScreen(
          controller: chat, mediaController: media, voiceController: voice));
  Future<void> closeWidget(WidgetTester tester) async {
    await voice.cancel();
    await tester.pumpWidget(const SizedBox());
    inbox.dispose();
    await recorder.events.close();
  }
}

Future<void> flush() => Future<void>.delayed(Duration.zero);
Future<void> until(Listenable source, bool Function() condition) async {
  if (condition()) return;
  final done = Completer<void>();
  void changed() {
    if (condition() && !done.isCompleted) done.complete();
  }

  source.addListener(changed);
  try {
    changed();
    await done.future.timeout(const Duration(seconds: 10));
  } finally {
    source.removeListener(changed);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  setUp(() async {
    final root =
        await Directory('.dart_tool/voice-tests').create(recursive: true);
    temporary = await root.createTemp('voice-');
  });
  tearDown(() async {
    await flush();
    final root = Directory('.dart_tool/voice-tests').absolute.path;
    if (!temporary.absolute.path.startsWith('$root${Platform.pathSeparator}')) {
      throw StateError('Invalid test directory');
    }
    if (await temporary.exists()) await temporary.delete(recursive: true);
  });

  test(
      'AUDIO codec preserves true nullable dimensions and generic private preview',
      () {
    final parsed = decodeAttachment(audioJson());
    expect(parsed.type, ChatMessageType.audio);
    expect(parsed.width, isNull);
    expect(chatTypeCode(ChatMessageType.audio), 'AUDIO');
    final message = ChatMessage(
        id: 1,
        conversationId: 10,
        sequence: 1,
        senderId: 2,
        clientMessageId: 'test',
        type: ChatMessageType.audio,
        attachment: parsed,
        createdAt: chatEpoch,
        readByRecipient: false);
    expect(message.preview, 'Đã gửi một tin nhắn thoại');
    for (final mutation in <Map<String, dynamic>>[
      {'width': 1},
      {'height': 1},
      {'durationMs': 120001},
      {'durationMs': null},
      {'sizeBytes': 10485761},
      {'mimeType': 'video/mp4'},
      {'rotationDegrees': 0}
    ]) {
      expect(() => decodeAttachment({...audioJson(), ...mutation}),
          throwsFormatException);
    }
  });
  test(
      'AUDIO REST uses existing typed routes, authenticated source and no actor/body spoofing',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((r) async {
      requests.add(r);
      if (r.url.path.endsWith('/messages')) {
        return http.Response(
            jsonEncode({
              'id': 1,
              'conversationId': 10,
              'sequence': 1,
              'senderId': 1,
              'clientMessageId': 'test-key',
              'type': 'AUDIO',
              'body': null,
              'attachment': audioJson(),
              'sharedPostId': null,
              'createdAt': chatEpoch.toIso8601String(),
              'readByRecipient': false
            }),
            201);
      }
      return http.Response(
          jsonEncode({
            'id': 8,
            'conversationId': 10,
            'type': 'AUDIO',
            'status': 'PENDING',
            'attachment': null
          }),
          201);
    }))
      ..setAuthToken('test-only');
    final repo = ChatApiRepository(api);
    await repo.reserve(10,
        clientUploadId: 'test-upload',
        type: ChatMessageType.audio,
        mimeType: 'audio/mp4',
        sizeBytes: 12);
    await repo.send(10,
        clientMessageId: 'test-key',
        type: ChatMessageType.audio,
        attachmentId: 8);
    expect(jsonDecode(requests.last.body),
        {'clientMessageId': 'test-key', 'type': 'AUDIO', 'attachmentId': 8});
    final source = repo.audio(10, audio);
    expect(source.uri.path, audio.contentPath);
    expect(source.headers['Authorization'], 'Bearer test-only');
    expect(source.uri.query, isEmpty);
    expect(source.toString(), 'PrivateMediaSource[redacted]');
  });
  for (final permission in [
    VoicePermission.denied,
    VoicePermission.permanentlyDenied
  ]) {
    test(
        'permission $permission is requested only on explicit record, never auto-starts',
        () async {
      final h = VoiceHarness(temporary);
      addTearDown(h.dispose);
      await h.ready();
      h.recorder.permission = permission;
      expect(h.recorder.permissions, 0);
      await h.voice.begin();
      expect(h.recorder.permissions, 1);
      expect(h.recorder.starts, 0);
      expect(h.voice.phase, ChatVoicePhase.failed);
      expect(h.voice.error, isNotNull);
      expect(h.repo.keys, isEmpty);
    });
  }
  test(
      'record stop preview requires confirmation and cancellation deletes private file',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    expect(h.voice.phase, ChatVoicePhase.recording);
    await h.voice.stop();
    expect(h.voice.phase, ChatVoicePhase.preview);
    expect(h.voice.clip!.durationMs, 1000);
    expect(h.repo.keys, isEmpty);
    final file = h.voice.clip!.file;
    expect(await file.exists(), isTrue);
    await h.voice.previewPlayer!.toggle();
    expect(h.voice.previewPlayer!.playing, isTrue);
    await h.voice.cancel();
    expect(h.voice.phase, ChatVoicePhase.idle);
    expect(await file.exists(), isFalse);
  });
  test(
      'native maximum-duration completion opens preview and never sends automatically',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    h.recorder.milliseconds = 119000;
    h.recorder.events.add(h.recorder.clip);
    await until(h.voice, () => h.voice.phase == ChatVoicePhase.preview);
    expect(h.voice.phase, ChatVoicePhase.preview);
    expect(h.voice.clip!.durationMs, 119000);
    expect(h.repo.keys, isEmpty);
  });
  test(
      'oversized duration and byte declarations fail closed and clean the capture',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    for (final overDuration in [true, false]) {
      h.recorder.milliseconds = overDuration ? 120001 : 1000;
      h.recorder.declaredBytes = overDuration ? 12 : 10485761;
      await h.voice.begin();
      final file = h.recorder.file!;
      await h.voice.stop();
      expect(h.voice.phase, ChatVoicePhase.failed);
      expect(await file.exists(), isFalse);
    }
    expect(h.repo.keys, isEmpty);
  });
  test('cancel while permission pending discards the late grant', () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    h.recorder.waitingPermission = Completer<VoicePermission>();
    final start = h.voice.begin();
    await flush();
    await h.voice.cancel();
    h.recorder.waitingPermission!.complete(VoicePermission.granted);
    await start;
    expect(h.recorder.starts, 0);
    expect(h.voice.phase, ChatVoicePhase.idle);
  });
  test(
      'late stop after session switch deletes old file and cannot revive its preview',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    final clip = h.recorder.clip;
    h.recorder.waitingStop = Completer<VoiceClip>();
    final stopping = h.voice.stop();
    h.inbox.bindSession(2);
    h.recorder.waitingStop!.complete(clip);
    await stopping;
    await flush();
    expect(h.voice.phase, ChatVoicePhase.idle);
    expect(h.voice.clip, isNull);
    expect(h.voice.canRecord, isFalse);
    expect(await clip.file.exists(), isFalse);
  });
  test(
      'failed send retains one upload/message key; retry confirms once and removes local recording',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    await h.voice.stop();
    final file = h.voice.clip!.file;
    h.repo.fail = true;
    await h.voice.send();
    expect(h.voice.phase, ChatVoicePhase.failed);
    expect(await file.exists(), isTrue);
    expect(h.files.reserves, 1);
    expect(h.files.uploads, 1);
    h.repo.fail = false;
    await h.voice.send();
    expect(h.repo.keys.length, 2);
    expect(h.repo.keys.toSet().length, 1);
    expect(h.files.reserves, 1);
    expect(h.files.uploads, 1);
    expect(h.voice.phase, ChatVoicePhase.idle);
    expect(await file.exists(), isFalse);
    expect(h.chat.messages.where((m) => m.type == ChatMessageType.audio).length,
        1);
  });
  test('duplicate voice confirm is locked while server outcome is pending',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    await h.voice.stop();
    h.repo.gate = Completer<ChatMessage>();
    final sending = h.voice.send();
    while (h.repo.keys.isEmpty) {
      await flush();
    }
    await h.voice.send();
    expect(h.repo.keys.length, 1);
    h.repo.gate!.complete(ChatMessage(
        id: 2,
        conversationId: 10,
        sequence: 2,
        senderId: 1,
        clientMessageId: h.repo.keys.single,
        type: ChatMessageType.audio,
        attachment: audio,
        createdAt: chatEpoch,
        readByRecipient: false));
    await sending;
    expect(h.voice.phase, ChatVoicePhase.idle);
  });
  test('background stops capture and pauses all audio; no auto-resume',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    await h.voice.begin();
    final file = h.recorder.file!;
    h.voice.setActive(false);
    await until(h.voice,
        () => h.voice.phase == ChatVoicePhase.idle && !file.existsSync());
    expect(h.voice.phase, ChatVoicePhase.idle);
    expect(await file.exists(), isFalse);
    h.voice.setActive(true);
    expect(h.recorder.starts, 1);
  });
  test(
      'remote playback revalidates metadata, pauses its peer, seeks and closes on session end',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    h.files.status = 'ATTACHED';
    final first = ChatAudioController(h.media,
        attachment: audio, remotePlayerFactory: (_) => FakePlayer());
    final second = ChatAudioController(h.media, attachment: audio,
        remotePlayerFactory: (source) {
      expect(source.headers['Authorization'], 'Bearer test-only');
      return FakePlayer();
    });
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await first.toggle();
    expect(first.playing, isTrue);
    await second.toggle();
    expect(first.playing, isFalse);
    expect(second.playing, isTrue);
    await second.seek(500);
    expect(second.position.inMilliseconds, 500);
    h.media.setPlaybackActive(false);
    await flush();
    expect(second.playing, isFalse);
    h.media.setPlaybackActive(true);
    expect(second.playing, isFalse);
    h.inbox.bindSession(3);
    await second.toggle();
    expect(second.player, isNull);
    expect(h.files.metadataReads, 2);
  });
  test('late playback authorization after logout never opens a player',
      () async {
    final h = VoiceHarness(temporary);
    addTearDown(h.dispose);
    await h.ready();
    h.files.waitingMetadata = Completer<ChatUpload>();
    var opened = 0;
    final player = ChatAudioController(h.media, attachment: audio,
        remotePlayerFactory: (_) {
      opened++;
      return FakePlayer();
    });
    addTearDown(player.dispose);
    final load = player.toggle();
    await flush();
    h.inbox.clear();
    h.files.waitingMetadata!
        .complete(const ChatUpload(8, 10, 'ATTACHED', audio));
    await load;
    expect(opened, 0);
    expect(player.player, isNull);
  });
  test(
      'Android adapter passes only its lease and safe file argument, requests permission on demand',
      () async {
    const channel = MethodChannel('vn.cirvia/voice_recorder');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'permission' ? 'granted' : null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final recorder = AndroidVoiceRecorder();
    expect(calls, isEmpty);
    expect(await recorder.requestPermission(), VoicePermission.granted);
    await recorder.cancel();
    await recorder.openSettings();
    expect(calls.map((c) => c.method), ['permission', 'cancel', 'settings']);
    for (final call in calls) {
      expect((call.arguments as Map).keys, ['owner']);
    }
  });
  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 393.0]) {
      testWidgets(
          'record preview/send keeps typed draft and cards fit $width dark=$dark',
          (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final h = VoiceHarness(temporary);
        await tester.pumpWidget(h.app(dark));
        await tester.pumpAndSettle();
        final input = find.byKey(const ValueKey('chat-message-input'));
        await tester.enterText(input, 'Bản nháp được giữ lại');
        await tester.pump();
        expect(
            tester
                .widget<IconButton>(
                    find.byKey(const ValueKey('chat-microphone')))
                .onPressed,
            isNotNull);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('chat-microphone')));
          await until(h.voice, () => h.voice.phase == ChatVoicePhase.recording);
        });
        await tester.pump();
        expect(find.text('Dừng ghi âm'), findsOneWidget);
        expect(h.repo.keys, isEmpty);
        await tester.runAsync(() async {
          await tester.tap(find.text('Dừng ghi âm'));
          await until(h.voice, () => h.voice.phase == ChatVoicePhase.preview);
        });
        await tester.pumpAndSettle();
        expect(find.text('Gửi bản ghi'), findsOneWidget);
        expect(h.repo.keys, isEmpty);
        await tester.runAsync(() async {
          await tester.tap(find.byTooltip('Phát tin nhắn thoại'));
          await until(
              h.voice.previewPlayer!, () => h.voice.previewPlayer!.playing);
        });
        await tester.pumpAndSettle();
        expect(find.byTooltip('Tạm dừng tin nhắn thoại'), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.text('Gửi bản ghi'));
          await until(h.voice, () => h.voice.phase == ChatVoicePhase.idle);
        });
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(input).controller!.text,
            'Bản nháp được giữ lại');
        expect(find.byKey(const ValueKey('chat-audio-card')), findsOneWidget);
        expect(find.byKey(const ValueKey('chat-text-bubble')),
            findsOneWidget); // prior incoming TEXT only.
        expect(h.repo.types, [ChatMessageType.audio]);
        expect(tester.takeException(), isNull);
        await h.closeWidget(tester);
      });
    }
  }
  testWidgets('received audio stays a separate card with no outer text bubble',
      (tester) async {
    final h = VoiceHarness(temporary);
    await h.ready();
    final message = ChatMessage(
        id: 4,
        conversationId: 10,
        sequence: 4,
        senderId: 2,
        clientMessageId: 'received',
        type: ChatMessageType.audio,
        attachment: audio,
        createdAt: chatEpoch,
        readByRecipient: false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ChatMessageBubble(
                message: message,
                mine: false,
                read: false,
                media: ChatAudioCard(media: h.media, attachment: audio)))));
    expect(find.byKey(const ValueKey('chat-text-bubble')), findsNothing);
    expect(find.byKey(const ValueKey('chat-audio-card')), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await h.dispose();
  });
}
