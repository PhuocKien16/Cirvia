import '../models/chat_models.dart';

enum ChatLiveKind {
  ready,
  subscribed,
  summary,
  message,
  read,
  resync,
  unavailable
}

class ChatLiveEvent {
  final ChatLiveKind kind;
  final int? conversationId, readerId, lastReadSequence;
  final ChatConversation? conversation;
  final ChatMessage? message;
  const ChatLiveEvent(this.kind,
      {this.conversationId,
      this.readerId,
      this.lastReadSequence,
      this.conversation,
      this.message});
}

abstract class ChatRealtime {
  Stream<ChatLiveEvent> get events;
  void start(int userId);
  void stop();
  void setActive(bool active);
  void subscribe(int conversationId);
  void unsubscribe(int conversationId);
}
