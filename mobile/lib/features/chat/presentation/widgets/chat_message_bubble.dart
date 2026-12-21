import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../domain/models/chat_models.dart';

class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine, read;
  final Widget? media;
  final String? peerName;
  final String? peerAvatarId;
  const ChatMessageBubble(
      {super.key,
      required this.message,
      required this.mine,
      required this.read,
      this.media,
      this.peerName,
      this.peerAvatarId});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    final showPeerAvatar = !mine && peerName != null;
    final content = Column(
        crossAxisAlignment:
            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (message.type == ChatMessageType.text)
            Container(
                key: const ValueKey('chat-text-bubble'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                    color: mine
                        ? CommunityTheme.brandBlue
                        : colors.receivedMessageColor,
                    borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(mine ? 20 : 6),
                        bottomRight: Radius.circular(mine ? 6 : 20))),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.body?.isNotEmpty == true)
                        Text(message.body!,
                            style: TextStyle(
                                fontSize: 14.5,
                                height: 1.42,
                                color: mine
                                    ? Colors.white
                                    : colors.textPrimaryColor)),
                    ]))
          else ...[
            if (media != null)
              media!
            else
              Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: colors.receivedMessageColor,
                      borderRadius: BorderRadius.circular(16)),
                  child: Text(message.type == ChatMessageType.sharedPost
                      ? 'Bài viết không còn khả dụng'
                      : message.preview)),
            if ((message.type == ChatMessageType.image ||
                    message.type == ChatMessageType.video) &&
                message.body?.isNotEmpty == true)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(message.body!,
                      style: TextStyle(
                          fontSize: 14.5,
                          height: 1.4,
                          color: colors.textPrimaryColor))),
          ],
          const SizedBox(height: 4),
          Row(
              key: const ValueKey('chat-message-metadata'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                    child: Text(
                        '${DateFormat('HH:mm').format(message.createdAt.toLocal())}${mine ? (read ? ' · Đã xem' : ' · Đã gửi') : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: colors.textSecondaryColor))),
                if (mine) ...[
                  const SizedBox(width: 4),
                  Icon(read ? CirviaIcons.checks : CirviaIcons.check,
                      size: 13,
                      color: read
                          ? colors.primaryColor
                          : colors.textSecondaryColor),
                ],
              ]),
        ]);

    return Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .84),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 5, horizontal: 12),
                child: showPeerAvatar
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: ProfileAvatar(
                                    displayName: peerName!,
                                    avatarId: peerAvatarId,
                                    backgroundColor: colors.primarySoft,
                                    foregroundColor: colors.primaryColor,
                                    radius: 15)),
                            const SizedBox(width: 8),
                            Flexible(child: content),
                          ])
                    : content)));
  }
}
