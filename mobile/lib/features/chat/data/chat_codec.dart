import '../domain/models/chat_models.dart';

ChatMessageType chatType(String value) => switch (value) {
      'TEXT' => ChatMessageType.text,
      'IMAGE' => ChatMessageType.image,
      'VIDEO' => ChatMessageType.video,
      'SHARED_POST' => ChatMessageType.sharedPost,
      'AUDIO' => ChatMessageType.audio,
      'STORY_REPLY' => ChatMessageType.storyReply,
      _ => throw const FormatException('Unsupported chat message type'),
    };
String chatTypeCode(ChatMessageType type) => switch (type) {
      ChatMessageType.text => 'TEXT',
      ChatMessageType.image => 'IMAGE',
      ChatMessageType.video => 'VIDEO',
      ChatMessageType.sharedPost => 'SHARED_POST',
      ChatMessageType.audio => 'AUDIO',
      ChatMessageType.storyReply => 'STORY_REPLY',
    };
Map<String, dynamic> chatJson(dynamic data) =>
    Map<String, dynamic>.from(data as Map);
ChatAttachment decodeAttachment(dynamic data) {
  final j = chatJson(data);
  if (!['IMAGE', 'VIDEO', 'AUDIO'].contains(j['type']) ||
      (j['type'] != 'AUDIO' &&
          (j['width'] is! int ||
              (j['width'] as int) < 1 ||
              j['height'] is! int ||
              (j['height'] as int) < 1))) {
    throw const FormatException('Invalid media dimensions/type');
  }
  if (j['type'] == 'AUDIO' &&
      (j['mimeType'] != 'audio/mp4' ||
          j['width'] != null ||
          j['height'] != null ||
          j['rotationDegrees'] != null ||
          j['durationMs'] is! int ||
          (j['durationMs'] as int) < 1 ||
          (j['durationMs'] as int) > 120000 ||
          j['sizeBytes'] is! int ||
          (j['sizeBytes'] as int) < 1 ||
          (j['sizeBytes'] as int) > 10485760)) {
    throw const FormatException('Invalid audio attachment');
  }
  return ChatAttachment(
      id: j['id'] as int,
      type: chatType(j['type'] as String),
      mimeType: j['mimeType'] as String,
      contentPath: j['contentPath'] as String,
      sizeBytes: j['sizeBytes'] as int,
      width: j['width'] as int?,
      height: j['height'] as int?,
      durationMs: j['durationMs'] as int?,
      rotationDegrees: j['rotationDegrees'] as int?);
}

ChatMessage decodeMessage(dynamic data) {
  final j = chatJson(data);
  if (j['type'] == 'STORY_REPLY' &&
      (j['body'] is! String ||
          (j['body'] as String).trim().isEmpty ||
          (j['body'] as String).runes.length > 2000 ||
          j['attachment'] != null ||
          j['sharedPostId'] != null ||
          (j['storyId'] != null &&
              (j['storyId'] is! int || (j['storyId'] as int) < 1)))) {
    throw const FormatException('Invalid Story reply shape');
  }
  if (j['type'] != 'STORY_REPLY' && j['storyId'] != null) {
    throw const FormatException('Unexpected Story reference');
  }
  if (j['type'] == 'AUDIO' &&
      (j['body'] != null ||
          j['sharedPostId'] != null ||
          j['attachment'] is! Map ||
          (j['attachment'] as Map)['type'] != 'AUDIO')) {
    throw const FormatException('Invalid audio message shape');
  }
  return ChatMessage(
      id: j['id'] as int,
      conversationId: j['conversationId'] as int,
      sequence: j['sequence'] as int,
      senderId: j['senderId'] as int,
      clientMessageId: j['clientMessageId'] as String,
      type: chatType(j['type'] as String),
      body: j['body'] as String?,
      attachment:
          j['attachment'] == null ? null : decodeAttachment(j['attachment']),
      sharedPostId: j['sharedPostId'] as int?,
      storyId: j['storyId'] as int?,
      createdAt: DateTime.parse(j['createdAt'] as String),
      readByRecipient: j['readByRecipient'] as bool);
}

ChatConversation decodeConversation(dynamic data) {
  final j = chatJson(data), p = chatJson(j['peer']);
  final available = p['available'] as bool;
  return ChatConversation(
      id: j['id'] as int,
      peer: ChatPeer(
          p['id'] as int,
          available,
          available ? p['displayName'] as String? : null,
          available ? p['avatarId'] as String? : null),
      createdAt: DateTime.parse(j['createdAt'] as String),
      lastActivityAt: DateTime.parse(j['lastActivityAt'] as String),
      unreadCount: j['unreadCount'] as int,
      canSend: j['canSend'] as bool,
      myLastReadSequence: j['myLastReadSequence'] as int,
      peerLastReadSequence: j['peerLastReadSequence'] as int,
      lastMessage:
          j['lastMessage'] == null ? null : decodeMessage(j['lastMessage']));
}

ChatUpload decodeUpload(dynamic data) {
  final j = chatJson(data);
  return ChatUpload(
      j['id'] as int,
      j['conversationId'] as int,
      j['status'] as String,
      j['attachment'] == null ? null : decodeAttachment(j['attachment']));
}
