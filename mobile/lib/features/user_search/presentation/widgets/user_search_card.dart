import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../../../friend_requests/presentation/widgets/relationship_actions.dart';
import '../../domain/models/user_search_model.dart';

class UserSearchCard extends StatelessWidget {
  final UserSearchModel user;
  final VoidCallback onTap;
  final FriendRequestController? relationships;
  const UserSearchCard(
      {super.key, required this.user, required this.onTap, this.relationships});

  @override
  Widget build(BuildContext context) => relationships == null
      ? _card(context)
      : ListenableBuilder(
          listenable: relationships!, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final state = relationships?.relationshipFor(user.id)?.state;
    final subtitle = user.bio?.isNotEmpty == true
        ? user.bio
        : switch (state) {
            RelationshipState.notFriends => 'Chưa kết bạn',
            RelationshipState.friends => 'Đã kết bạn',
            RelationshipState.requestSent => 'Đang chờ phản hồi',
            RelationshipState.requestReceived => 'Đã gửi lời mời kết bạn',
            _ => null,
          };
    final colors = CommunityTheme.of(context);
    return Card(
      color: colors.surfaceColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
              color:
                  colors.dark ? colors.borderColor : colors.borderSoftColor)),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Expanded(
                child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(10),
                    child: Row(children: [
                      ProfileAvatar(
                          displayName: user.displayName,
                          avatarId: user.avatarId,
                          radius: 23,
                          backgroundColor: colors.primarySoft,
                          foregroundColor: colors.primaryColor),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(user.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 15,
                                    height: 1.3,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimaryColor)),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: colors.textSecondaryColor)),
                            ],
                          ])),
                    ]))),
            if (relationships != null) ...[
              const SizedBox(width: 8),
              SizedBox(
                  width: state == RelationshipState.notFriends ||
                          state == RelationshipState.friends
                      ? 80
                      : 104,
                  child: RelationshipActions(
                      userId: user.id,
                      controller: relationships!,
                      compact: true)),
            ],
          ])),
    );
  }
}
