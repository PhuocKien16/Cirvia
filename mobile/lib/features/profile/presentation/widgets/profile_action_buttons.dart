import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';

class ProfileActionButtons extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onRequests;
  const ProfileActionButtons(
      {super.key, required this.onEdit, required this.onRequests});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    final shape = WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)));
    const textStyle =
        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2);
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
        height: 48 * (textScale < 1 ? 1 : textScale),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
              child: FilledButton(
                  key: const ValueKey('profile-edit-button'),
                  style: FilledButton.styleFrom(
                          backgroundColor: CommunityTheme.brandBlue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          textStyle: textStyle,
                          padding: padding)
                      .copyWith(shape: shape),
                  onPressed: onEdit,
                  child: _label(CirviaIcons.editProfile, 'Chỉnh sửa hồ sơ'))),
          const SizedBox(width: 12),
          Expanded(
              child: OutlinedButton(
                  key: const ValueKey('profile-requests-button'),
                  style: OutlinedButton.styleFrom(
                          foregroundColor: colors.primaryColor,
                          backgroundColor: colors.surfaceColor,
                          side: BorderSide(color: colors.borderColor),
                          minimumSize: const Size(0, 48),
                          textStyle: textStyle,
                          padding: padding)
                      .copyWith(shape: shape),
                  onPressed: onRequests,
                  child: _label(CirviaIcons.friendRequest, 'Lời mời kết bạn'))),
        ]));
  }

  Widget _label(IconData icon, String text) =>
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 17),
        const SizedBox(width: 6),
        Flexible(child: Text(text, textAlign: TextAlign.center))
      ]);
}
