import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

class CommunityListState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? description;
  final bool loading;
  final VoidCallback? onRetry;
  const CommunityListState(
      {super.key,
      required this.message,
      this.icon = Icons.people_outline,
      this.description,
      this.loading = false,
      this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (loading)
          SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2.2, color: colors.primaryColor))
        else
          Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: colors.primaryTint, shape: BoxShape.circle),
              child: Icon(icon, size: 26, color: colors.primaryColor)),
        const SizedBox(height: 16),
        Text(message,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: loading ? 14 : 15,
                fontWeight: loading ? FontWeight.w500 : FontWeight.w600,
                height: 1.45,
                color: loading
                    ? colors.textSecondaryColor
                    : colors.textPrimaryColor)),
        if (description != null) ...[
          const SizedBox(height: 8),
          Text(description!,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: colors.textSecondaryColor)),
        ],
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Thử lại')),
        ],
      ]),
    );
  }
}
