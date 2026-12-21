import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../domain/models/friend_model.dart';
import '../controllers/friends_controller.dart';
import 'unfriend_menu.dart';

class FriendCard extends StatelessWidget {
  final FriendModel friend;
  final FriendsController controller;
  const FriendCard({super.key, required this.friend, required this.controller});
  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Material(
        color: colors.surfaceColor,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colors.borderSoftColor)),
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            leading: ProfileAvatar(
                displayName: friend.displayName,
                avatarId: friend.avatarId,
                radius: 25,
                backgroundColor: colors.primarySoft,
                foregroundColor: colors.primaryColor),
            title: Text(friend.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimaryColor)),
            subtitle:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (friend.bio != null && friend.bio!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(friend.bio!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: colors.textSecondaryColor)),
                ),
              const SizedBox(height: 3),
              Text(
                  'Kết bạn ${DateFormatter.timeAgo(friend.friendsSince).toLowerCase()}',
                  style: TextStyle(
                      color: colors.textMutedColor,
                      fontSize: 12,
                      height: 1.35)),
            ]),
            trailing: !controller.isOwnList
                ? null
                : UnfriendMenu(
                    userId: friend.userId,
                    version: friend.version,
                    controller: controller),
            onTap: () async {
              await Navigator.of(context)
                  .pushNamed('/public-profile', arguments: friend.userId);
              if (context.mounted) await controller.refresh();
            },
          ),
          if (controller.isOwnList && controller.isBusy(friend.userId))
            const LinearProgressIndicator(),
          if (controller.isOwnList &&
              controller.errorFor(friend.userId) != null)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(controller.errorFor(friend.userId)!,
                    style: TextStyle(color: colors.errorColor))),
        ]));
  }
}
