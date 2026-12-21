import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

class CommunityCountChip extends StatelessWidget {
  final int? count;
  final String label;
  const CommunityCountChip(
      {super.key, required this.count, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: CommunityTheme.of(context).primarySoft,
            borderRadius: BorderRadius.circular(100)),
        child: Text('${count ?? '—'} $label',
            style: TextStyle(
                color: CommunityTheme.of(context).primaryDarkColor,
                fontSize: 12,
                height: 1.2,
                fontWeight: FontWeight.w600)),
      );
}
