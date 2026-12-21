import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

/// Compact connection status banner for real WebSocket / network states.
class CirviaConnectionBanner extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool warning;

  const CirviaConnectionBanner({
    super.key,
    required this.label,
    this.icon = Icons.wifi_off_rounded,
    this.warning = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    final bg = warning ? colors.warningBackgroundColor : colors.primaryTint;
    final border = warning ? colors.warningBorderColor : colors.primarySoft;
    final fg = warning ? colors.warningColor : colors.primaryColor;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                  color: colors.textSupportingColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
