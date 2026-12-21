import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

class CommunitySegments extends StatelessWidget {
  final List<String> labels;
  const CommunitySegments({super.key, required this.labels});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final colors = CommunityTheme.of(context);
    return Container(
      key: const ValueKey('community-segments'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: colors.elevatedSurfaceColor,
          borderRadius: BorderRadius.circular(14)),
      child: TabBar(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
            color: colors.surfaceColor,
            borderRadius: BorderRadius.circular(10),
            boxShadow: colors.dark
                ? null
                : const [
                    BoxShadow(
                        color: Color(0x0A0F172A),
                        blurRadius: 6,
                        offset: Offset(0, 1))
                  ]),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        labelColor: colors.primaryColor,
        unselectedLabelColor: colors.textSecondaryColor,
        labelStyle:
            const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
        tabs: labels
            .map((label) => Tab(
                height: 40 * (scale < 1 ? 1 : scale),
                child: Text(label, textAlign: TextAlign.center)))
            .toList(),
      ),
    );
  }
}
