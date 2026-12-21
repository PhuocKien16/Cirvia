import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_repository.dart';

final chatEpoch = DateTime.utc(2026, 11, 19, 8);
ChatMessage chatMessage(int sequence,
        {String? clientId,
        int sender = 2,
        String body = 'Xin chào 👩🏽‍💻 🇻🇳'}) =>
    ChatMessage(
        id: sequence,
        conversationId: 10,
        sequence: sequence,
        senderId: sender,
        clientMessageId: clientId ?? 'server-$sequence',
        type: ChatMessageType.text,
        body: body,
        createdAt: chatEpoch.add(Duration(minutes: sequence)),
        readByRecipient: false);
ChatConversation chatConversation(
        {int id = 10,
        int unread = 0,
        int last = 1,
        int myRead = 0,
        int peerRead = 0,
        bool available = true,
        bool canSend = true}) =>
    ChatConversation(
        id: id,
        peer: ChatPeer(2, available, available ? 'Bạn Cirvia' : null, null),
        createdAt: chatEpoch,
        lastActivityAt: chatEpoch.add(Duration(minutes: last)),
        unreadCount: unread,
        canSend: canSend,
        myLastReadSequence: myRead,
        peerLastReadSequence: peerRead,
        lastMessage: last == 0 ? null : chatMessage(last));

class ChatFixture implements ChatRepository {
  Future<ChatConversationPage> Function(int)? list;
  Future<ChatMessageSlice> Function(int?)? history;
  Future<ChatMessage> Function(String, String?)? sending;
  ChatConversation summary = chatConversation();
  final List<String> keys = [];
  final List<int?> cursors = [];
  int reads = 0, starts = 0;
  @override
  Future<ChatConversationPage> conversations({int page = 0}) async =>
      list == null
          ? ChatConversationPage([summary], page, 1, 1)
          : await list!(page);
  @override
  Future<ChatConversation> conversation(int id) async => summary;
  @override
  Future<ChatConversation> start(int recipientId) async {
    starts++;
    return summary;
  }

  @override
  Future<ChatMessageSlice> messages(int id, {int? beforeSequence}) async {
    cursors.add(beforeSequence);
    return history == null
        ? ChatMessageSlice([chatMessage(1)], false, null)
        : await history!(beforeSequence);
  }

  @override
  Future<ChatMessage> send(int id,
      {required String clientMessageId,
      required ChatMessageType type,
      String? body,
      int? attachmentId}) async {
    keys.add(clientMessageId);
    return sending == null
        ? chatMessage(2, clientId: clientMessageId, sender: 1, body: body ?? '')
        : await sending!(clientMessageId, body);
  }

  @override
  Future<ChatReadState> read(int id, int lastReadMessageId) async {
    reads++;
    return ChatReadState(id, lastReadMessageId, 0);
  }
}
