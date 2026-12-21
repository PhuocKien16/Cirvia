enum ChatMessageType { text, image, video, sharedPost, audio, storyReply }

class ChatPeer {
  final int id;
  final bool available;
  final String? displayName, avatarId;
  const ChatPeer(this.id, this.available, this.displayName, this.avatarId);
  String get label =>
      available ? (displayName ?? 'Người dùng') : 'Người dùng không khả dụng';
}

class ChatAttachment {
  final int id;
  final ChatMessageType type;
  final String mimeType, contentPath;
  final int sizeBytes;
  final int? width, height;
  final int? durationMs, rotationDegrees;
  const ChatAttachment(
      {required this.id,
      required this.type,
      required this.mimeType,
      required this.contentPath,
      required this.sizeBytes,
      required this.width,
      required this.height,
      this.durationMs,
      this.rotationDegrees});
}

class ChatMessage {
  final int id, conversationId, sequence, senderId;
  final String clientMessageId;
  final ChatMessageType type;
  final String? body;
  final ChatAttachment? attachment;
  final int? sharedPostId;
  final int? storyId;
  final DateTime createdAt;
  final bool readByRecipient;
  const ChatMessage(
      {required this.id,
      required this.conversationId,
      required this.sequence,
      required this.senderId,
      required this.clientMessageId,
      required this.type,
      this.body,
      this.attachment,
      this.sharedPostId,
      this.storyId,
      required this.createdAt,
      required this.readByRecipient});
  String get preview => switch (type) {
        ChatMessageType.image => 'Đã gửi một ảnh',
        ChatMessageType.video => 'Đã gửi một video',
        ChatMessageType.sharedPost => 'Đã chia sẻ một bài viết',
        ChatMessageType.audio => 'Đã gửi một tin nhắn thoại',
        ChatMessageType.storyReply => 'Đã trả lời tin của bạn',
        ChatMessageType.text => body ?? '',
      };
}

class ChatConversation {
  final int id, unreadCount, myLastReadSequence, peerLastReadSequence;
  final ChatPeer peer;
  final DateTime createdAt, lastActivityAt;
  final ChatMessage? lastMessage;
  final bool canSend;
  const ChatConversation(
      {required this.id,
      required this.peer,
      required this.createdAt,
      required this.lastActivityAt,
      required this.unreadCount,
      required this.canSend,
      required this.myLastReadSequence,
      required this.peerLastReadSequence,
      this.lastMessage});
  int get lastSequence => lastMessage?.sequence ?? 0;
}

class ChatConversationPage {
  final List<ChatConversation> content;
  final int number, totalPages, totalElements;
  const ChatConversationPage(
      this.content, this.number, this.totalPages, this.totalElements);
}

class ChatMessageSlice {
  final List<ChatMessage> content;
  final bool hasMore;
  final int? nextBeforeSequence;
  const ChatMessageSlice(this.content, this.hasMore, this.nextBeforeSequence);
}

class ChatReadState {
  final int conversationId, lastReadSequence, unreadCount;
  const ChatReadState(
      this.conversationId, this.lastReadSequence, this.unreadCount);
}

class ChatUpload {
  final int id, conversationId;
  final String status;
  final ChatAttachment? attachment;
  const ChatUpload(this.id, this.conversationId, this.status, this.attachment);
}
