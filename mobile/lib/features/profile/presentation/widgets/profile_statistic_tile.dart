import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';

class ProfileStatisticTile extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;
  final bool restricted;
  final VoidCallback? onTap;
  const ProfileStatisticTile(
      {super.key,
      required this.value,
      required this.label,
      this.icon,
      this.restricted = false,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    final leadingIcon =
        icon ?? (restricted ? CirviaIcons.lock : CirviaIcons.posts);
    return Material(
        color: colors.elevatedSurfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
            button: onTap != null,
            child: InkWell(
                onTap: onTap,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                  color: colors.dark
                                      ? colors.primaryTint
                                      : colors.surfaceColor,
                                  shape: BoxShape.circle),
                              child: Icon(
                                  restricted ? CirviaIcons.lock : leadingIcon,
                                  size: 19,
                                  color: restricted
                                      ? colors.textSecondaryColor
                                      : colors.primaryColor)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: restricted ? 12 : 18,
                                        height: 1.15,
                                        fontWeight: FontWeight.w800,
                                        color: colors.textPrimaryColor)),
                                const SizedBox(height: 2),
                                Text(label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.2,
                                        fontWeight: FontWeight.w500,
                                        color: colors.textSecondaryColor)),
                              ])),
                        ])))));
  }
}
