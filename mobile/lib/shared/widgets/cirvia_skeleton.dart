import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

/// Subtle animated skeleton placeholder for Cirvia Design System 2.0.
class CirviaSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  const CirviaSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.circle = false,
  });

  @override
  State<CirviaSkeletonBox> createState() => _CirviaSkeletonBoxState();
}

class _CirviaSkeletonBoxState extends State<CirviaSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    final base = colors.elevatedSurfaceColor;
    final highlight = colors.dark
        ? colors.borderColor.withValues(alpha: 0.9)
        : colors.borderColor.withValues(alpha: 0.65);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Container(
        width: widget.circle ? widget.height : widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(base, highlight, _controller.value),
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              widget.circle ? null : BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Edge-to-edge post loading placeholder matching the redesigned Feed surface.
class CirviaPostSkeleton extends StatelessWidget {
  const CirviaPostSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Container(
      color: colors.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CirviaSkeletonBox(height: 44, circle: true),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CirviaSkeletonBox(width: 132, height: 14, radius: 6),
                    SizedBox(height: 6),
                    CirviaSkeletonBox(width: 84, height: 11, radius: 5),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14),
          CirviaSkeletonBox(height: 13, radius: 6),
          SizedBox(height: 8),
          CirviaSkeletonBox(width: 240, height: 13, radius: 6),
          SizedBox(height: 14),
          CirviaSkeletonBox(height: 184, radius: 14),
        ],
      ),
    );
  }
}
