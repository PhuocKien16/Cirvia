import '../models/chat_models.dart';

abstract class ChatRepository {
  Future<ChatConversationPage> conversations({int page = 0});
  Future<ChatConversation> conversation(int id);
  Future<ChatConversation> start(int recipientId);
  Future<ChatMessageSlice> messages(int id, {int? beforeSequence});
  Future<ChatMessage> send(int id,
      {required String clientMessageId,
      required ChatMessageType type,
      String? body,
      int? attachmentId});
  Future<ChatReadState> read(int id, int lastReadMessageId);
}
