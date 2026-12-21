import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cirvia_mobile/core/network/private_media_source.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/stories/domain/story_models.dart';
import 'package:cirvia_mobile/features/stories/domain/story_repository.dart';

final storyPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAEAAAABQCAIAAAAm3eQSAAAAkElEQVR4nO3PUQkAIBTAwFfGZMa3hCH8OITBAtxm7fN1wwUNaEEDWtCAFjSgBQ1oQQNa0IAWNKAFDWhBA1rQgBY0oAUNaEEDWtCAFjSgBQ1oQQNa0IAWNKAFDWhBA1rQgBY0oAUNaEEDWtCAFjSgBQ1oQQNa0IAWNKAFDWhBA1rQgBY0oAUNaEEDWtCAFjx2AV1N/aW7CnriAAAAAElFTkSuQmCC');
StoryDetail storyDetail(
    {int id = 9,
    int owner = 2,
    Duration ttl = const Duration(hours: 24),
    bool video = false}) {
  final now = DateTime.utc(2026, 11, 20, 13),
      expires = DateTime.utc(2026, 11, 20, 13).add(ttl);
  return StoryDetail(
      id,
      StoryAuthor(owner, 'Tác giả thật theo fixture', null),
      'Caption test',
      expires.subtract(const Duration(hours: 24)),
      expires,
      now,
      false,
      owner == 1 ? 0 : null,
      StoryMedia(video, video ? 'video/mp4' : 'image/png', storyPng.length, 64,
          80, video ? 1000 : null, '/api/v1/stories/$id/content'));
}

Map<String, dynamic> storyJson(StoryDetail story) => {
      'id': story.id,
      'author': {
        'userId': story.author.userId,
        'displayName': story.author.displayName,
        'avatarUrl': story.author.avatarUrl
      },
      'caption': story.caption,
      'createdAt': story.createdAt.toIso8601String(),
      'expiresAt': story.expiresAt.toIso8601String(),
      'serverNow': story.serverNow.toIso8601String(),
      'seen': story.seen,
      'seenCount': story.seenCount,
      'media': {
        'type': story.media.video ? 'VIDEO' : 'IMAGE',
        'mimeType': story.media.mimeType,
        'sizeBytes': story.media.sizeBytes,
        'width': story.media.width,
        'height': story.media.height,
        'durationMs': story.media.durationMs,
        'rotationDegrees': story.media.video ? 0 : null,
        'contentPath': story.media.contentPath
      },
    };
ChatMessage storyMessage(
        {String key = '00000000-0000-4000-8000-000000000001',
        String body = 'Trả lời ❤️',
        int? storyId = 9,
        int id = 5}) =>
    ChatMessage(
        id: id,
        conversationId: 10,
        sequence: id,
        senderId: 1,
        clientMessageId: key,
        type: ChatMessageType.storyReply,
        body: body,
        storyId: storyId,
        createdAt: DateTime.utc(2026, 11, 20, 13),
        readByRecipient: false);

/// Test-only ports. Runtime always receives StoryApiRepository from ServiceLocator.
class StoryFixture implements StoryRepository {
  StoryDetail value = storyDetail();
  Future<StoryDetail> Function(int)? getDetail;
  Future<Uint8List> Function()? getImage;
  Future<StoryFeed> Function(String?)? getFeed;
  Future<ChatMessage> Function(int, String, String)? sendReply;
  Future<StoryUpload> Function(Future<void>)? uploadAction;
  Future<StoryDetail> Function(int, String, String?)? publishing;
  Future<void> Function()? viewing;
  List<StoryReplyPreview> previewRows = [];
  final replyKeys = <String>[],
      reserveKeys = <String>[],
      publishKeys = <String>[],
      captions = <String?>[];
  int details = 0, images = 0, views = 0, deletes = 0, uploads = 0;
  @override
  Future<StoryDetail> detail(int id) async {
    details++;
    return getDetail == null ? value : await getDetail!(id);
  }

  @override
  Future<Uint8List> image(StoryDetail story) async {
    images++;
    return getImage == null ? storyPng : await getImage!();
  }

  @override
  PrivateMediaSource video(StoryDetail story) => PrivateMediaSource(
      Uri.parse('http://localhost/api/v1/stories/${story.id}/content'),
      {'Authorization': 'Bearer test-only'},
      1);
  @override
  Future<StoryFeed> feed({String? cursor}) async => getFeed == null
      ? StoryFeed(value.serverNow,
          StoryGroup(const StoryAuthor(1, 'Bạn', null), []), [], null)
      : await getFeed!(cursor);
  @override
  Future<void> seen(int id) async {
    views++;
    await viewing?.call();
  }

  @override
  Future<void> delete(int id) async {
    deletes++;
  }

  @override
  Future<StoryUpload> reserve(StoryDraft draft, String key) async {
    reserveKeys.add(key);
    return const StoryUpload(8, 'PENDING');
  }

  @override
  Future<StoryUpload> upload(int id, StoryDraft draft, String sha,
      Future<void> cancelled, void Function(int, int) progress) async {
    uploads++;
    progress(draft.sizeBytes, draft.sizeBytes);
    return uploadAction == null
        ? StoryUpload(id, 'READY')
        : await uploadAction!(cancelled);
  }

  @override
  Future<StoryDetail> publish(int uploadId, String key, String? caption) async {
    publishKeys.add(key);
    captions.add(caption);
    return publishing == null
        ? storyDetail(owner: 1)
        : await publishing!(uploadId, key, caption);
  }

  @override
  Future<ChatMessage> reply(int id, String key, String body) async {
    replyKeys.add(key);
    return sendReply == null
        ? storyMessage(key: key, body: body, storyId: id)
        : await sendReply!(id, key, body);
  }

  @override
  Future<List<StoryReplyPreview>> previews(
          int conversation, List<int> messages) async =>
      previewRows;
}

class StoryPickerFixture implements StoryPicker {
  StoryDraft? selected;
  Future<StoryDraft?> Function()? picking;
  final discarded = <StoryDraft>[];
  @override
  Future<StoryDraft?> pick({required bool video, bool camera = false}) async =>
      picking == null ? selected : await picking!();
  @override
  Future<StoryDraft> crop(StoryDraft draft) async => draft;
  @override
  Future<void> discard(StoryDraft draft) async {
    discarded.add(draft);
  }
}
