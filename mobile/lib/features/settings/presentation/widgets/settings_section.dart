import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';

class SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsSection(
      {super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(title,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                    color: CommunityTheme.of(context).textSecondaryColor)),
          ),
          Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 66, endIndent: 14),
                  children[i],
                ]
              ])),
        ]),
      );
}

class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool destructive;
  const SettingsTile(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      required this.onTap,
      this.destructive = false});

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? CommunityTheme.of(context).destructiveColor
        : CommunityTheme.of(context).textPrimaryColor;
    return InkWell(
        onTap: onTap,
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              if (destructive)
                SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(icon, size: 22, color: color))
              else
                Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                        color: CommunityTheme.of(context).primaryTint,
                        borderRadius: BorderRadius.circular(10)),
                    child: Icon(icon,
                        size: 21,
                        color: CommunityTheme.of(context).primaryColor)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: color)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!,
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: CommunityTheme.of(context)
                                  .textSecondaryColor)),
                    ],
                  ])),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right,
                  size: 20,
                  color: destructive
                      ? CommunityTheme.of(context).destructiveColor
                      : CommunityTheme.of(context).textMutedColor),
            ])));
  }
}
