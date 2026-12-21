import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';

/// The shared tap target for every post action, including bookmark loading.
class PostActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onTap;
  final bool active;
  final bool loading;
  final Widget? iconWidget;
  final VoidCallback? onLongPress;

  const PostActionButton({
    super.key,
    required this.icon,
    required this.label,
    this.tooltip,
    this.onTap,
    this.active = false,
    this.loading = false,
    this.iconWidget,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      selected: active,
      child: TextButton(
        onPressed: onTap,
        onLongPress: onLongPress,
        style: TextButton.styleFrom(
          foregroundColor: active
              ? CommunityTheme.of(context).primaryColor
              : CommunityTheme.of(context).textSecondaryColor,
          disabledForegroundColor: CommunityTheme.of(context)
              .textSecondaryColor
              .withValues(alpha: .55),
          backgroundColor: active
              ? CommunityTheme.of(context).primarySoft.withValues(alpha: .45)
              : Colors.transparent,
          minimumSize: const Size(0, 48),
          fixedSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(
            fontSize: 12,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: loading
                      ? CircularProgressIndicator(
                          strokeWidth: 2,
                          color: CommunityTheme.of(context).primaryColor,
                        )
                      : iconWidget ?? Icon(icon, size: 18),
                ),
                const SizedBox(width: 4),
                Text(label, maxLines: 1, textAlign: TextAlign.center),
              ],
            )),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
