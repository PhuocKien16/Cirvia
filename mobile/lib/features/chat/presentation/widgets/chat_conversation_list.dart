import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../controllers/chat_inbox_controller.dart';

class ChatConversationList extends StatelessWidget {
  final ChatInboxController controller;
  final String query;
  const ChatConversationList(
      {super.key, required this.controller, this.query = ''});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.items
            .where(
                (c) => c.peer.label.toLowerCase().contains(query.toLowerCase()))
            .toList();
        final colors = CommunityTheme.of(context);
        return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (controller.loading) const LinearProgressIndicator(),
                  if (controller.error != null)
                    ChatProblem(controller.error!, onRetry: controller.refresh),
                  if (items.isEmpty &&
                      !controller.loading &&
                      controller.error == null)
                    ChatEmpty(
                        title: query.isEmpty
                            ? 'Chưa có cuộc trò chuyện'
                            : 'Không tìm thấy cuộc trò chuyện',
                        description: query.isEmpty
                            ? 'Hãy nhắn tin với bạn bè để bắt đầu kết nối.'
                            : 'Tìm kiếm chỉ áp dụng cho các cuộc trò chuyện đã tải.',
                        action: query.isEmpty ? 'Xem danh sách bạn bè' : null,
                        onAction: () =>
                            Navigator.of(context).pushNamed('/friends')),
                  for (final c in items) _conversationCard(context, colors, c),
                  if (controller.hasMore)
                    Center(
                        child: TextButton(
                            onPressed: controller.loadingMore
                                ? null
                                : controller.loadMore,
                            child: Text(controller.loadingMore
                                ? 'Đang tải...'
                                : 'Xem thêm cuộc trò chuyện'))),
                ]));
      });

  Widget _conversationCard(
      BuildContext context, CommunityColors colors, dynamic c) {
    final unread = (c.unreadCount as int) > 0;
    final cardColor = unread
        ? (colors.dark
            ? colors.primaryTint.withValues(alpha: 0.65)
            : colors.primaryTint)
        : colors.surfaceColor;
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
            decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: colors.dark
                    ? Border.all(
                        color: unread ? colors.primarySoft : colors.borderColor)
                    : null,
                boxShadow: colors.dark
                    ? null
                    : const [
                        BoxShadow(
                            color: Color(0x0A0F172A),
                            blurRadius: 12,
                            offset: Offset(0, 3))
                      ]),
            clipBehavior: Clip.antiAlias,
            child: Material(
                color: Colors.transparent,
                child: InkWell(
                    onTap: () async {
                      await Navigator.of(context)
                          .pushNamed('/chat-conversation', arguments: c.id);
                      await controller.refresh();
                    },
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Stack(clipBehavior: Clip.none, children: [
                                ProfileAvatar(
                                    displayName: c.peer.label,
                                    avatarId: c.peer.available
                                        ? c.peer.avatarId
                                        : null,
                                    backgroundColor: colors.primarySoft,
                                    foregroundColor: colors.primaryColor,
                                    radius: 26),
                                if (unread)
                                  Positioned(
                                      top: 0,
                                      right: 0,
                                      child: Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                              color: CommunityTheme.brandBlue,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                  color: cardColor,
                                                  width: 2)))),
                              ]),
                              const SizedBox(width: 14),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                              child: Text(c.peer.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontSize: 15.5,
                                                      height: 1.25,
                                                      fontWeight: unread
                                                          ? FontWeight.w700
                                                          : FontWeight.w600,
                                                      color: colors
                                                          .textPrimaryColor))),
                                          const SizedBox(width: 8),
                                          Text(chatTime(c.lastActivityAt),
                                              style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: unread
                                                      ? FontWeight.w600
                                                      : FontWeight.w400,
                                                  color: unread
                                                      ? colors.primaryColor
                                                      : colors
                                                          .textSecondaryColor)),
                                        ]),
                                    const SizedBox(height: 5),
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                              child: Text(
                                                  c.lastMessage?.preview ??
                                                      'Bắt đầu cuộc trò chuyện',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontSize: 13.5,
                                                      height: 1.35,
                                                      fontWeight: unread
                                                          ? FontWeight.w500
                                                          : FontWeight.w400,
                                                      color: unread
                                                          ? colors
                                                              .textSupportingColor
                                                          : colors
                                                              .textSecondaryColor))),
                                          if (unread) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                    color: CommunityTheme
                                                        .brandBlue,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999)),
                                                child: Text(
                                                    c.unreadCount > 99
                                                        ? '99+'
                                                        : '${c.unreadCount}',
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700))),
                                          ],
                                        ]),
                                  ])),
                            ]))))));
  }
}

String chatTime(DateTime time) {
  final local = time.toLocal(), now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day)
      .difference(DateTime(local.year, local.month, local.day))
      .inDays;
  if (day == 0) return DateFormat('HH:mm').format(local);
  if (day == 1) return 'Hôm qua';
  return DateFormat('dd/MM/yyyy').format(local);
}

class ChatProblem extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ChatProblem(this.message, {super.key, required this.onRetry});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        Text(message,
            textAlign: TextAlign.center,
            style:
                TextStyle(color: CommunityTheme.of(context).destructiveColor)),
        TextButton(onPressed: onRetry, child: const Text('Thử lại'))
      ]));
}

class ChatEmpty extends StatelessWidget {
  final String title, description;
  final String? action;
  final VoidCallback? onAction;
  const ChatEmpty(
      {super.key,
      required this.title,
      required this.description,
      this.action,
      this.onAction});
  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Container(
        margin: const EdgeInsets.symmetric(vertical: 20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: colors.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: colors.dark
                ? null
                : const [
                    BoxShadow(
                        color: Color(0x080F172A),
                        blurRadius: 12,
                        offset: Offset(0, 3))
                  ],
            border: colors.dark ? Border.all(color: colors.borderColor) : null),
        child: Column(children: [
          CircleAvatar(
              radius: 28,
              backgroundColor: colors.primaryTint,
              child: Icon(CirviaIcons.messages,
                  size: 26, color: colors.primaryColor)),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          Text(description,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondaryColor)),
          if (action != null)
            Padding(
                padding: const EdgeInsets.only(top: 16),
                child: FilledButton(onPressed: onAction, child: Text(action!))),
        ]));
  }
}
