import '../../../../core/network/api_client.dart';
import 'dart:io';
import 'dart:typed_data';
import '../../../../core/network/private_media_source.dart';
import '../../domain/repositories/chat_media_repository.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/repositories/chat_share_repository.dart';
import '../chat_codec.dart';

class ChatApiRepository
    implements ChatRepository, ChatMediaRepository, ChatShareRepository {
  final ApiClient client;
  ChatApiRepository(this.client);
  @override
  Future<ChatMessage> share(int conversationId,
          {required String clientMessageId, required int postId}) async =>
      decodeMessage(
          await client.post('/conversations/$conversationId/messages', body: {
        'clientMessageId': clientMessageId,
        'type': 'SHARED_POST',
        'sharedPostId': postId,
      }));

  @override
  Future<List<SharedPostPreview>> sharedPosts(
      int conversationId, List<int> messageIds) async {
    final data = await client.get(
        '/conversations/$conversationId/shared-posts?messageIds=${messageIds.join(',')}');
    return (data as List).map((item) {
      final j = chatJson(item);
      final allowed = j['available'] == true;
      return SharedPostPreview(
          j['messageId'] as int,
          j['postId'] as int,
          allowed,
          allowed ? j['authorDisplayName'] as String? : null,
          allowed ? j['textExcerpt'] as String? : null,
          allowed ? j['thumbnailUrl'] as String? : null);
    }).toList();
  }

  String _content(int conversationId, ChatAttachment a) {
    final expected =
        '/api/v1/conversations/$conversationId/attachments/${a.id}/content';
    if (a.contentPath != expected) {
      throw ApiException('Đường dẫn media không hợp lệ.',
          code: 'INVALID_MEDIA_PATH');
    }
    return '/conversations/$conversationId/attachments/${a.id}/content';
  }

  @override
  Future<ChatUpload> reserve(int conversationId,
          {required String clientUploadId,
          required ChatMessageType type,
          required String mimeType,
          required int sizeBytes}) async =>
      decodeUpload(await client
          .post('/conversations/$conversationId/attachments', body: {
        'clientUploadId': clientUploadId,
        'type': chatTypeCode(type),
        'mimeType': mimeType,
        'sizeBytes': sizeBytes
      }));
  @override
  Future<ChatUpload> upload(int conversationId, int attachmentId, File file,
          {required String mimeType,
          required String sha256,
          required int sizeBytes,
          required Future<void> cancelled,
          required void Function(int sent, int total) onProgress}) async =>
      decodeUpload(await client.uploadChatFile(
          '/conversations/$conversationId/attachments/$attachmentId/content',
          file,
          mimeType: mimeType,
          sha256: sha256,
          sizeBytes: sizeBytes,
          cancelled: cancelled,
          onProgress: onProgress));
  @override
  Future<ChatUpload> metadata(int conversationId, int attachmentId) async =>
      decodeUpload(await client
          .get('/conversations/$conversationId/attachments/$attachmentId'));
  @override
  Future<Uint8List> image(int conversationId, ChatAttachment attachment) =>
      client.privateChatBytes(_content(conversationId, attachment),
          maxBytes: 5 * 1024 * 1024);
  @override
  PrivateMediaSource video(int conversationId, ChatAttachment attachment) =>
      client.privateChatMedia(_content(conversationId, attachment));
  @override
  PrivateMediaSource audio(int conversationId, ChatAttachment attachment) {
    if (attachment.type != ChatMessageType.audio) {
      throw ApiException('Tin nhắn thoại không hợp lệ.', code: 'INVALID_AUDIO');
    }
    return client.privateChatMedia(_content(conversationId, attachment));
  }

  @override
  Future<ChatConversationPage> conversations({int page = 0}) async {
    final j = chatJson(await client.get('/conversations?page=$page&size=20'));
    return ChatConversationPage(
        (j['content'] as List).map(decodeConversation).toList(),
        j['number'] as int,
        j['totalPages'] as int,
        j['totalElements'] as int);
  }

  @override
  Future<ChatConversation> conversation(int id) async =>
      decodeConversation(await client.get('/conversations/$id'));
  @override
  Future<ChatConversation> start(int recipientId) async => decodeConversation(
      await client.post('/conversations', body: {'recipientId': recipientId}));
  @override
  Future<ChatMessageSlice> messages(int id, {int? beforeSequence}) async {
    final j = chatJson(await client.get(
        '/conversations/$id/messages?limit=30${beforeSequence == null ? '' : '&beforeSequence=$beforeSequence'}'));
    return ChatMessageSlice((j['content'] as List).map(decodeMessage).toList(),
        j['hasMore'] as bool, j['nextBeforeSequence'] as int?);
  }

  @override
  Future<ChatMessage> send(int id,
          {required String clientMessageId,
          required ChatMessageType type,
          String? body,
          int? attachmentId}) async =>
      decodeMessage(await client.post('/conversations/$id/messages', body: {
        'clientMessageId': clientMessageId,
        'type': chatTypeCode(type),
        if (body != null) 'body': body,
        if (attachmentId != null) 'attachmentId': attachmentId,
      }));
  @override
  Future<ChatReadState> read(int id, int lastReadMessageId) async {
    final j = chatJson(await client.patch('/conversations/$id/read',
        body: {'lastReadMessageId': lastReadMessageId}));
    return ChatReadState(j['conversationId'] as int,
        j['lastReadSequence'] as int, j['unreadCount'] as int);
  }
}
