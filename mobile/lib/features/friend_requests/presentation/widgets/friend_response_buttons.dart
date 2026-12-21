import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';

/// Callbacks retain their existing request/version and controller busy guard.
class FriendResponseButtons extends StatelessWidget {
  final VoidCallback? onAccept, onReject;
  final Key? acceptKey, rejectKey;
  const FriendResponseButtons(
      {super.key,
      required this.onAccept,
      required this.onReject,
      this.acceptKey,
      this.rejectKey});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const text =
        TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w600);
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 4);
    return SizedBox(
      height: 48 * (scale < 1 ? 1 : scale),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
            child: FilledButton(
                key: acceptKey,
                onPressed: onAccept,
                style: FilledButton.styleFrom(
                    backgroundColor: CommunityTheme.brandBlue,
                    foregroundColor: CommunityTheme.onBrand,
                    disabledBackgroundColor:
                        CommunityTheme.of(context).primarySoft,
                    disabledForegroundColor:
                        CommunityTheme.of(context).textSecondaryColor,
                    shape: shape,
                    padding: padding,
                    textStyle: text),
                child: const Text('Chấp nhận', textAlign: TextAlign.center))),
        const SizedBox(width: 8),
        Expanded(
            child: OutlinedButton(
                key: rejectKey,
                onPressed: onReject,
                style: OutlinedButton.styleFrom(
                    backgroundColor: CommunityTheme.of(context).surfaceColor,
                    foregroundColor:
                        CommunityTheme.of(context).textSecondaryColor,
                    side: BorderSide(
                        color: CommunityTheme.of(context).borderColor),
                    shape: shape,
                    padding: padding,
                    textStyle: text),
                child: const Text('Từ chối', textAlign: TextAlign.center))),
      ]),
    );
  }
}
