import 'dart:io';
import 'dart:typed_data';
import '../../../../core/network/private_media_source.dart';
import '../models/chat_models.dart';

abstract class ChatMediaRepository {
  Future<ChatUpload> reserve(int conversationId,
      {required String clientUploadId,
      required ChatMessageType type,
      required String mimeType,
      required int sizeBytes});
  Future<ChatUpload> upload(int conversationId, int attachmentId, File file,
      {required String mimeType,
      required String sha256,
      required int sizeBytes,
      required Future<void> cancelled,
      required void Function(int sent, int total) onProgress});
  Future<ChatUpload> metadata(int conversationId, int attachmentId);
  Future<Uint8List> image(int conversationId, ChatAttachment attachment);
  PrivateMediaSource video(int conversationId, ChatAttachment attachment);
  PrivateMediaSource audio(int conversationId, ChatAttachment attachment);
}
