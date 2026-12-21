import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../domain/models/friend_notification_model.dart';

class FriendNotificationCard extends StatelessWidget {
  final FriendNotificationModel notification;
  final bool opening;
  final VoidCallback onOpen;
  const FriendNotificationCard(
      {super.key,
      required this.notification,
      required this.opening,
      required this.onOpen});

  String _timestamp(DateTime value) {
    final local = value.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final unread = n.readAt == null;
    final accepted = n.type == FriendNotificationType.accepted;
    final content = accepted
        ? 'Đã chấp nhận lời mời kết bạn của bạn.'
        : n.actionable
            ? 'Đã gửi cho bạn một lời mời kết bạn.'
            : 'Lời mời này đã được xử lý hoặc thu hồi.';
    return Semantics(
        label: unread ? 'Thông báo chưa đọc' : 'Thông báo đã đọc',
        child: Card(
          color: unread
              ? CommunityTheme.of(context).primaryTint
              : CommunityTheme.of(context).surfaceColor,
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                  color: unread
                      ? CommunityTheme.of(context).primarySoft
                      : CommunityTheme.of(context).dark
                          ? CommunityTheme.of(context).borderColor
                          : CommunityTheme.of(context).borderSoftColor)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: opening ? null : onOpen,
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (n.actor.avatarId?.isNotEmpty ?? false)
                        ProfileAvatar(
                            displayName: n.actor.displayName,
                            avatarId: n.actor.avatarId,
                            radius: 23)
                      else
                        CircleAvatar(
                            radius: 23,
                            backgroundColor:
                                CommunityTheme.of(context).primarySoft,
                            child: Icon(
                                accepted
                                    ? Icons.how_to_reg_outlined
                                    : Icons.person_add_alt_1_outlined,
                                color: CommunityTheme.of(context).primaryColor,
                                size: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Row(children: [
                              Expanded(
                                  child: Text(n.actor.displayName,
                                      style: TextStyle(
                                          fontSize: 14,
                                          height: 1.35,
                                          fontWeight: FontWeight.w600,
                                          color: CommunityTheme.of(context)
                                              .textPrimaryColor))),
                              const SizedBox(width: 8),
                              if (unread)
                                Semantics(
                                    excludeSemantics: true,
                                    child: const SizedBox(
                                        key:
                                            ValueKey('notification-unread-dot'),
                                        width: 8,
                                        height: 8,
                                        child: DecoratedBox(
                                            decoration: BoxDecoration(
                                                color: CommunityTheme.brandBlue,
                                                shape: BoxShape.circle)))),
                            ]),
                            const SizedBox(height: 6),
                            Text(content,
                                style: TextStyle(
                                    fontSize: 13,
                                    color: CommunityTheme.of(context)
                                        .textSupportingColor,
                                    height: 1.45)),
                            const SizedBox(height: 8),
                            Wrap(spacing: 12, runSpacing: 4, children: [
                              Tooltip(
                                  message: _timestamp(n.createdAt),
                                  child: Text(
                                      DateFormatter.timeAgo(n.createdAt),
                                      style: TextStyle(
                                          color: CommunityTheme.of(context)
                                              .textSecondaryColor,
                                          fontSize: 12))),
                            ]),
                            const SizedBox(height: 8),
                            SizedBox(
                                height: 2,
                                child: opening
                                    ? const LinearProgressIndicator()
                                    : null),
                            if (!accepted && n.actionable) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                      onPressed: opening ? null : onOpen,
                                      style: FilledButton.styleFrom(
                                          backgroundColor:
                                              CommunityTheme.brandBlue,
                                          foregroundColor:
                                              CommunityTheme.onBrand,
                                          minimumSize: const Size(0, 44),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10))),
                                      child: const Text('Xem lời mời kết bạn',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600))))
                            ],
                          ])),
                    ])),
          ),
        ));
  }
}
