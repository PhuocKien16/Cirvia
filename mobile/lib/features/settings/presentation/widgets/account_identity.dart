import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/domain/models/user_model.dart';

class AccountIdentity extends StatelessWidget {
  final UserModel user;
  final String subtitle;
  const AccountIdentity(
      {super.key, required this.user, required this.subtitle});

  @override
  Widget build(BuildContext context) => Row(children: [
        if (user.avatarId == null || user.avatarId!.isEmpty)
          CircleAvatar(
              radius: 27,
              backgroundColor: CommunityTheme.of(context).primarySoft,
              foregroundColor: CommunityTheme.of(context).primaryColor,
              child: const Icon(Icons.person_outline, size: 28))
        else
          ProfileAvatar(
              displayName: user.displayName,
              avatarId: user.avatarId,
              radius: 27,
              backgroundColor: CommunityTheme.of(context).primarySoft,
              foregroundColor: CommunityTheme.of(context).primaryColor),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              user.displayName.isEmpty
                  ? 'Chưa có tên hiển thị'
                  : user.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 17,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: CommunityTheme.of(context).textPrimaryColor)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: CommunityTheme.of(context).textSecondaryColor)),
        ])),
      ]);
}
