import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class AuthorIdentity extends StatelessWidget {
  final int userId;
  final String displayName;
  final String? avatarId;
  final AuthController? authController;
  final String? subtitle;
  final double radius;
  final TextStyle? nameStyle;
  final Color? avatarBackgroundColor, avatarForegroundColor, subtitleColor;
  const AuthorIdentity({
    super.key,
    required this.userId,
    required this.displayName,
    this.avatarId,
    this.authController,
    this.subtitle,
    this.radius = 20,
    this.nameStyle,
    this.avatarBackgroundColor,
    this.avatarForegroundColor,
    this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    Widget identity() {
      final current = authController?.currentUser;
      final own = current?.id == userId;
      final name = own ? current!.displayName : displayName;
      final avatar = own ? current!.avatarId : avatarId;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.of(context).pushNamed(
          own ? '/profile' : '/public-profile',
          arguments: userId,
        ),
        child: Row(children: [
          ProfileAvatar(
              displayName: name,
              avatarId: avatar,
              radius: radius,
              backgroundColor: avatarBackgroundColor,
              foregroundColor: avatarForegroundColor),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: nameStyle ??
                        TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.of(context).textPrimaryColor,
                            fontSize: 14)),
                if (subtitle != null)
                  Text(subtitle!,
                      style: TextStyle(
                          color: subtitleColor ??
                              AppTheme.of(context).textSecondaryColor,
                          fontSize: 12)),
              ])),
        ]),
      );
    }

    return authController == null
        ? identity()
        : ListenableBuilder(
            listenable: authController!, builder: (_, __) => identity());
  }
}
