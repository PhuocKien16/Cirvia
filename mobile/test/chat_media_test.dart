import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/network/private_media_source.dart';
import 'package:cirvia_mobile/features/chat/data/repositories/chat_api_repository.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_media_repository.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_media_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/chat_emoji_picker.dart';
import 'support/chat_fixture.dart';

const attachment = ChatAttachment(
    id: 8,
    type: ChatMessageType.image,
    mimeType: 'image/png',
    contentPath: '/api/v1/conversations/10/attachments/8/content',
    sizeBytes: 16,
    width: 1,
    height: 1);

class MediaFixture implements ChatMediaRepository {
  int reserves = 0, uploads = 0;
  String? key, checksum;
  Future<ChatUpload> Function(Future<void>)? uploading;
  Future<Uint8List> Function()? download;
  String status = 'PENDING';
  @override
  Future<ChatUpload> reserve(int id,
      {required String clientUploadId,
      required ChatMessageType type,
      required String mimeType,
      required int sizeBytes}) async {
    reserves++;
    key = clientUploadId;
    return ChatUpload(8, id, status, null);
  }

  @override
  Future<ChatUpload> metadata(int id, int aid) async =>
      ChatUpload(aid, id, status, attachment);
  @override
  Future<ChatUpload> upload(int id, int aid, File file,
      {required String mimeType,
      required String sha256,
      required int sizeBytes,
      required Future<void> cancelled,
      required void Function(int sent, int total) onProgress}) async {
    uploads++;
    checksum = sha256;
    onProgress(sizeBytes, sizeBytes);
    if (uploading != null) return uploading!(cancelled);
    status = 'READY';
    return ChatUpload(aid, id, 'READY', attachment);
  }

  @override
  Future<Uint8List> image(int id, ChatAttachment a) async =>
      download == null ? Uint8List(1) : await download!();
  @override
  PrivateMediaSource video(int id, ChatAttachment a) => PrivateMediaSource(
      Uri.parse(
          'http://127.0.0.1/api/v1/conversations/10/attachments/8/content'),
      {'Authorization': 'Bearer test-only'},
      1);
  @override
  PrivateMediaSource audio(int id, ChatAttachment a) => video(id, a);
}

void main() {
  late Directory temporary;
  setUp(() async {
    final root =
        await Directory('.dart_tool/t29-tests').create(recursive: true);
    temporary = await root.createTemp('chat-');
  });
  tearDown(() async {
    final root = Directory('.dart_tool/t29-tests').absolute.path;
    if (!temporary.absolute.path.startsWith('$root${Platform.pathSeparator}')) {
      throw StateError('Unexpected temporary path');
    }
    await temporary.delete(recursive: true);
  });
  Future<File> png() async => File('${temporary.path}/test.png')
      .writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0, 0, 0, 0, 0]);
  test(
      'binary PUT streams bytes with JWT, length and SHA; no multipart or public URL',
      () async {
    final file = await png(), bytes = await file.readAsBytes();
    final api = ApiClient(client: MockClient.streaming((request, body) async {
      expect(request.method, 'PUT');
      expect(
          request.url.path, '/api/v1/conversations/10/attachments/8/content');
      expect(request.url.hasQuery, false);
      expect(request.headers['Authorization'], 'Bearer test-only');
      expect(request.headers['Content-Type'], 'image/png');
      expect(request.contentLength, bytes.length);
      expect(request.headers['X-Content-SHA256'], 'a' * 64);
      expect(await body.toBytes(), bytes);
      return http.StreamedResponse(
          Stream.value(utf8.encode(
              '{"id":8,"conversationId":10,"type":"IMAGE","status":"READY","attachment":null}')),
          200);
    }))
      ..setAuthToken('test-only');
    final repo = ChatApiRepository(api), cancelled = Completer<void>();
    final progress = <int>[];
    final result = await repo.upload(10, 8, file,
        mimeType: 'image/png',
        sha256: 'a' * 64,
        sizeBytes: bytes.length,
        cancelled: cancelled.future,
        onProgress: (sent, _) => progress.add(sent));
    expect(result.status, 'READY');
    expect(progress.last, bytes.length);
  });
  test(
      'private media rejects arbitrary/cross-conversation contentPath before sending JWT',
      () async {
    var requests = 0;
    final repo = ChatApiRepository(ApiClient(client: MockClient((r) async {
      requests++;
      return http.Response('', 200);
    }))
      ..setAuthToken('test-only'));
    const malicious = ChatAttachment(
        id: 8,
        type: ChatMessageType.video,
        mimeType: 'video/mp4',
        contentPath: 'https://untrusted.invalid/private',
        sizeBytes: 1,
        width: 1,
        height: 1);
    expect(() => repo.video(10, malicious), throwsA(isA<ApiException>()));
    expect(requests, 0);
    final source = MediaFixture().video(10, attachment);
    expect(source.toString(), 'PrivateMediaSource[redacted]');
    expect(source.toString().contains('test-only'), false);
  });
  test('private image 401 invalidates session; byte limit is enforced',
      () async {
    var invalidated = 0;
    final api =
        ApiClient(client: MockClient((r) async => http.Response('', 401)))
          ..setAuthToken('test-only');
    api.onAuthenticationFailure = () async {
      invalidated++;
    };
    await expectLater(
        api.privateChatBytes('/conversations/10/attachments/8/content',
            maxBytes: 4),
        throwsA(isA<ApiException>()));
    expect(invalidated, 1);
    final big = ApiClient(
        client:
            MockClient((r) async => http.Response.bytes([1, 2, 3, 4, 5], 200)))
      ..setAuthToken('test-only');
    await expectLater(
        big.privateChatBytes('/conversations/10/attachments/8/content',
            maxBytes: 4),
        throwsA(isA<ApiException>()));
  });
  test(
      'media send retry reuses upload and message keys after ready/ambiguous send',
      () async {
    final repo = ChatFixture(), upload = MediaFixture();
    var attempt = 0;
    repo.sending = (key, body) async {
      if (attempt++ == 0) throw ApiException('Timeout');
      return chatMessage(2, sender: 1, clientId: key, body: body ?? '');
    };
    final inbox = ChatInboxController(repo)..bindSession(1),
        c = ChatConversationController(10, inbox);
    await c.refresh();
    final media = ChatMediaController(c, upload);
    final draft = await ChatMediaController.inspect(await png(), video: false);
    media.drafts.add(draft);
    await media.sendQueued('Ảnh 👋');
    expect(draft.phase, ChatMediaPhase.failed);
    await media.retry(draft);
    expect(upload.reserves, 1);
    expect(upload.uploads, 1);
    expect(repo.keys, [draft.clientMessageId, draft.clientMessageId]);
    expect(upload.checksum!.length, 64);
    expect(media.drafts, isEmpty);
    media.dispose();
    c.dispose();
    inbox.dispose();
  });
  test(
      'cancelling an in-flight upload prevents message POST and clears on logout',
      () async {
    final repo = ChatFixture(), upload = MediaFixture();
    final entered = Completer<void>();
    upload.uploading = (cancelled) async {
      entered.complete();
      await cancelled;
      throw ApiException('Cancelled');
    };
    final inbox = ChatInboxController(repo)..bindSession(1),
        c = ChatConversationController(10, inbox);
    await c.refresh();
    final media = ChatMediaController(c, upload);
    final draft = await ChatMediaController.inspect(await png(), video: false);
    media.drafts.add(draft);
    final sending = media.sendQueued('');
    await entered.future;
    media.cancel(draft);
    await sending;
    expect(repo.keys, isEmpty);
    expect(media.drafts, isEmpty);
    media.drafts
        .add(await ChatMediaController.inspect(await png(), video: false));
    inbox.clear();
    expect(media.drafts, isEmpty);
    media.dispose();
    c.dispose();
    inbox.dispose();
  });
  test('picker validation checks magic bytes and actual file size', () async {
    final fake = await File('${temporary.path}/not-really.png')
        .writeAsString('plain text, no image');
    await expectLater(ChatMediaController.inspect(fake, video: false),
        throwsA(isA<ChatMediaValidation>()));
    final large =
        await File('${temporary.path}/large.png').open(mode: FileMode.write);
    await large.truncate(5 * 1024 * 1024 + 1);
    await large.close();
    await expectLater(
        ChatMediaController.inspect(File('${temporary.path}/large.png'),
            video: false),
        throwsA(isA<ChatMediaValidation>()));
  });
  testWidgets('emoji picker inserts at cursor and deletes complete ZWJ emoji',
      (tester) async {
    final text = TextEditingController(text: 'Xin  nhé')
      ..selection = const TextSelection.collapsed(offset: 4);
    ChatEmojiPicker.insert(text, '👨‍👩‍👧‍👦');
    expect(text.text, 'Xin 👨‍👩‍👧‍👦 nhé');
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ChatEmojiPicker(textController: text))));
    await tester.tap(find.byTooltip('Xóa emoji'));
    await tester.pump();
    expect(text.text, 'Xin  nhé');
    await tester.pumpWidget(const SizedBox());
    text.dispose();
  });
}
