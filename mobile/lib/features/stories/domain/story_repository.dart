import 'dart:typed_data';
import '../../../core/network/private_media_source.dart';
import '../../chat/domain/models/chat_models.dart';
import 'story_models.dart';

abstract class StoryRepository {
  Future<StoryFeed> feed({String? cursor});
  Future<StoryDetail> detail(int id);
  Future<void> seen(int id);
  Future<void> delete(int id);
  Future<StoryUpload> reserve(StoryDraft draft, String key);
  Future<StoryUpload> upload(int id, StoryDraft draft, String sha,
      Future<void> cancelled, void Function(int, int) progress);
  Future<StoryDetail> publish(int uploadId, String key, String? caption);
  Future<ChatMessage> reply(int id, String key, String body);
  Future<List<StoryReplyPreview>> previews(
      int conversation, List<int> messages);
  Future<Uint8List> image(StoryDetail story);
  PrivateMediaSource video(StoryDetail story);
}

abstract class StoryPicker {
  Future<StoryDraft?> pick({required bool video, bool camera = false});
  Future<StoryDraft> crop(StoryDraft draft);
  Future<void> discard(StoryDraft draft);
}
