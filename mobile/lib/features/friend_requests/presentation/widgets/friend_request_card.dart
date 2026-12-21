import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/community_theme.dart';
import 'friend_response_buttons.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../domain/models/friend_request_model.dart';
import '../controllers/friend_request_controller.dart';

class FriendRequestCard extends StatelessWidget {
  final FriendRequestModel request;
  final bool incoming;
  final FriendRequestController controller;
  const FriendRequestCard(
      {super.key,
      required this.request,
      required this.incoming,
      required this.controller});

  Future<void> _respond(
      BuildContext context, int userId, FriendRequestAction action) async {
    final messenger = ScaffoldMessenger.of(context);
    final success = await controller.respond(
        userId: userId,
        requestId: request.id,
        version: request.version,
        action: action);
    if (!success || !messenger.mounted) return;
    final message = switch (action) {
      FriendRequestAction.accept => 'Đã chấp nhận lời mời.',
      FriendRequestAction.reject => 'Đã từ chối lời mời.',
      FriendRequestAction.cancel => 'Đã hủy lời mời.',
    };
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = incoming ? request.requester : request.addressee;
    final busy = controller.isBusy(user.id);
    final error = controller.errorFor(user.id);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final buttonHeight = 48.0 * (textScale < 1 ? 1 : textScale);
    final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)));
    final secondaryStyle = OutlinedButton.styleFrom(
      foregroundColor: CommunityTheme.of(context).textSecondaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ).copyWith(shape: buttonShape);
    return Card(
      color: CommunityTheme.of(context).surfaceColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: CommunityTheme.of(context).borderColor)),
      child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                await Navigator.of(context)
                    .pushNamed('/public-profile', arguments: user.id);
                if (context.mounted) await controller.refreshLists();
              },
              child: Row(children: [
                ProfileAvatar(
                    displayName: user.displayName,
                    avatarId: user.avatarId,
                    radius: 23,
                    backgroundColor: CommunityTheme.of(context).primarySoft,
                    foregroundColor: CommunityTheme.of(context).primaryColor),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(user.displayName,
                          style: TextStyle(
                              fontSize: 14,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color:
                                  CommunityTheme.of(context).textPrimaryColor),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Tooltip(
                          message: DateFormatter.timeAgo(request.updatedAt),
                          child: Text(
                              incoming
                                  ? 'Đã gửi lời mời kết bạn'
                                  : DateFormatter.timeAgo(request.updatedAt),
                              style: TextStyle(
                                  color: CommunityTheme.of(context)
                                      .textSecondaryColor,
                                  fontSize: 12,
                                  height: 1.4))),
                    ])),
                Icon(Icons.chevron_right,
                    color: CommunityTheme.of(context).textSecondaryColor),
              ]),
            ),
            const SizedBox(height: 8),
            if (!incoming)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Đang chờ phản hồi',
                      style: TextStyle(
                          color:
                              CommunityTheme.of(context).textSecondaryColor))),
            SizedBox(
                height: 2,
                child: busy ? const LinearProgressIndicator() : null),
            const SizedBox(height: 2),
            SizedBox(
                height: buttonHeight,
                child: incoming
                    ? FriendResponseButtons(
                        acceptKey: ValueKey('request-accept-${request.id}'),
                        rejectKey: ValueKey('request-reject-${request.id}'),
                        onAccept: busy
                            ? null
                            : () => _respond(
                                context, user.id, FriendRequestAction.accept),
                        onReject: busy
                            ? null
                            : () => _respond(
                                context, user.id, FriendRequestAction.reject))
                    : OutlinedButton(
                        style: secondaryStyle,
                        onPressed: busy
                            ? null
                            : () => _respond(
                                context, user.id, FriendRequestAction.cancel),
                        child: const Text('Hủy lời mời'))),
            if (error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error,
                      style: TextStyle(
                          color: CommunityTheme.of(context).errorColor))),
          ])),
    );
  }
}
