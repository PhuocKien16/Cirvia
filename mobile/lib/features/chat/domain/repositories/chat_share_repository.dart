import '../models/chat_models.dart';

class SharedPostPreview {
  final int messageId, postId;
  final bool available;
  final String? authorDisplayName, textExcerpt, thumbnailUrl;
  const SharedPostPreview(this.messageId, this.postId, this.available,
      this.authorDisplayName, this.textExcerpt, this.thumbnailUrl);
}

abstract class ChatShareRepository {
  Future<ChatMessage> share(int conversationId,
      {required String clientMessageId, required int postId});
  Future<List<SharedPostPreview>> sharedPosts(
      int conversationId, List<int> messageIds);
}
