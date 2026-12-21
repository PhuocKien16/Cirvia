import 'dart:typed_data';
import '../../../core/network/api_client.dart';
import '../../../core/network/private_media_source.dart';
import '../../chat/data/chat_codec.dart';
import '../../chat/domain/models/chat_models.dart';
import '../domain/story_models.dart';
import '../domain/story_repository.dart';

Map<String, dynamic> _json(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
StoryAuthor _author(dynamic raw) {
  final j = _json(raw);
  return StoryAuthor(j['userId'] as int, j['displayName'] as String,
      j['avatarUrl'] as String?);
}

StoryDetail decodeStory(dynamic raw) {
  final j = _json(raw), m = _json(j['media']);
  final id = j['id'] as int, video = m['type'] == 'VIDEO';
  if (!['IMAGE', 'VIDEO'].contains(m['type']) ||
      id < 1 ||
      m['width'] is! int ||
      (m['width'] as int) < 1 ||
      m['height'] is! int ||
      (m['height'] as int) < 1 ||
      m['sizeBytes'] is! int ||
      (m['sizeBytes'] as int) < 1 ||
      (m['sizeBytes'] as int) > (video ? 10485760 : 5242880) ||
      (video &&
          (m['mimeType'] != 'video/mp4' ||
              m['durationMs'] is! int ||
              (m['durationMs'] as int) < 1 ||
              (m['durationMs'] as int) > 15000)) ||
      (!video &&
          !['image/jpeg', 'image/png', 'image/webp'].contains(m['mimeType'])) ||
      m['contentPath'] != '/api/v1/stories/$id/content') {
    throw const FormatException('Invalid private Story media');
  }
  final created = DateTime.parse(j['createdAt'] as String),
      expires = DateTime.parse(j['expiresAt'] as String),
      now = DateTime.parse(j['serverNow'] as String);
  if (expires.difference(created) != const Duration(hours: 24)) {
    throw const FormatException('Invalid Story deadline');
  }
  return StoryDetail(
      id,
      _author(j['author']),
      j['caption'] as String?,
      created,
      expires,
      now,
      j['seen'] as bool,
      j['seenCount'] as int?,
      StoryMedia(
          video,
          m['mimeType'] as String,
          m['sizeBytes'] as int,
          m['width'] as int,
          m['height'] as int,
          m['durationMs'] as int?,
          m['contentPath'] as String));
}

StoryGroup _group(dynamic raw) {
  final j = _json(raw);
  return StoryGroup(
      _author(j['author']),
      (j['stories'] as List).map((v) {
        final s = _json(v);
        return StoryRef(s['id'] as int,
            DateTime.parse(s['expiresAt'] as String), s['seen'] as bool);
      }));
}

class StoryApiRepository implements StoryRepository {
  final ApiClient client;
  StoryApiRepository(this.client);
  @override
  Future<StoryFeed> feed({String? cursor}) async {
    final j = _json(await client.get(
        '/stories/feed?limit=20${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}'));
    return StoryFeed(DateTime.parse(j['serverNow'] as String), _group(j['own']),
        (j['items'] as List).map(_group).toList(), j['nextCursor'] as String?);
  }

  @override
  Future<StoryDetail> detail(int id) async =>
      decodeStory(await client.get('/stories/$id'));
  @override
  Future<void> seen(int id) async {
    await client.post('/stories/$id/views');
  }

  @override
  Future<void> delete(int id) async {
    await client.delete('/stories/$id');
  }

  StoryUpload _upload(dynamic raw) {
    final j = _json(raw);
    return StoryUpload(j['id'] as int, j['status'] as String);
  }

  @override
  Future<StoryUpload> reserve(StoryDraft draft, String key) async =>
      _upload(await client.post('/stories/uploads', body: {
        'clientUploadId': key,
        'type': draft.video ? 'VIDEO' : 'IMAGE',
        'mimeType': draft.mimeType,
        'sizeBytes': draft.sizeBytes
      }));
  @override
  Future<StoryUpload> upload(int id, StoryDraft draft, String sha,
          Future<void> cancelled, void Function(int, int) progress) async =>
      _upload(await client.uploadStoryFile(
          '/stories/uploads/$id/content', draft.file,
          mimeType: draft.mimeType,
          sha256: sha,
          sizeBytes: draft.sizeBytes,
          cancelled: cancelled,
          onProgress: progress));
  @override
  Future<StoryDetail> publish(
          int uploadId, String key, String? caption) async =>
      decodeStory(await client.post('/stories', body: {
        'clientStoryId': key,
        'uploadId': uploadId,
        if (caption != null) 'caption': caption
      }));
  @override
  Future<ChatMessage> reply(int id, String key, String body) async =>
      decodeMessage(await client.post('/stories/$id/replies',
          body: {'clientMessageId': key, 'body': body}));
  @override
  Future<List<StoryReplyPreview>> previews(
      int conversation, List<int> messages) async {
    if (messages.isEmpty || messages.length > 50) {
      throw const FormatException('Invalid preview batch');
    }
    final raw = await client.get(
        '/conversations/$conversation/story-replies?messageIds=${messages.join(',')}');
    return (raw as List).map((v) {
      final j = _json(v);
      return StoryReplyPreview(j['messageId'] as int, j['storyId'] as int?,
          j['available'] == true ? decodeStory(j['story']) : null);
    }).toList();
  }

  String _content(StoryDetail story) {
    if (story.media.contentPath != '/api/v1/stories/${story.id}/content') {
      throw ApiException('Đường dẫn tin không hợp lệ.',
          code: 'INVALID_MEDIA_PATH');
    }
    return '/stories/${story.id}/content';
  }

  @override
  Future<Uint8List> image(StoryDetail story) =>
      client.privateStoryBytes(_content(story), maxBytes: 5242880);
  @override
  PrivateMediaSource video(StoryDetail story) =>
      client.privateStoryMedia(_content(story));
}
