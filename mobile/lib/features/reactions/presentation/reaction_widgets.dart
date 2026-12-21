import 'package:flutter/material.dart';
import '../../../shared/theme/community_theme.dart';
import '../../posts/presentation/widgets/post_action_button.dart';
import '../domain/reaction.dart';
import 'reaction_controller.dart';
import 'reaction_scope.dart';
import 'reactor_list_sheet.dart';

void _feedback(
    BuildContext context, ReactionController c, ReactionTarget target) {
  final message = c.error(target);
  if (context.mounted && message != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class ReactionButton extends StatelessWidget {
  final ReactionTarget target;
  final ReactionSummary? initial;
  final bool compact, iconOnly;
  const ReactionButton(
      {super.key,
      required this.target,
      this.initial,
      this.compact = false,
      this.iconOnly = false});
  Future<void> _choose(BuildContext context, ReactionController c) async {
    final mine = c.value(target, initial)?.myReaction;
    final selected = await showModalBottomSheet<ReactionType>(
        context: context,
        useSafeArea: true,
        backgroundColor: CommunityTheme.of(context).surfaceColor,
        builder: (ctx) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Chọn cảm xúc',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: CommunityTheme.of(context).textPrimaryColor)),
              const SizedBox(height: 16),
              Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in ReactionType.values)
                      Semantics(
                          selected: mine == type,
                          button: true,
                          label: type.label,
                          child: SizedBox(
                              width: 92,
                              child: TextButton(
                                  key: ValueKey('pick-${type.code}'),
                                  onPressed: () => Navigator.pop(ctx, type),
                                  style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 72),
                                      backgroundColor: mine == type
                                          ? CommunityTheme.of(context)
                                              .primarySoft
                                          : null),
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(type.emoji,
                                            style:
                                                const TextStyle(fontSize: 30)),
                                        const SizedBox(height: 6),
                                        Text(type.label,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .textPrimaryColor))
                                      ])))),
                  ]),
            ])));
    if (selected == null || !context.mounted) return;
    if (!await c.set(target, selected, initial: initial) && context.mounted) {
      _feedback(context, c, target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ReactionScope.maybeOf(context);
    final summary = c?.value(target, initial), type = summary?.myReaction;
    final enabled =
        c != null && c.userId != null && summary != null && !c.busy(target);
    Future<void> tap() async {
      if (!await c!.set(target, type == null ? ReactionType.like : null,
              initial: initial) &&
          context.mounted) {
        _feedback(context, c, target);
      }
    }

    if (compact) {
      final label = type?.label ?? 'Thích';
      return Tooltip(
          message: summary == null
              ? 'Cảm xúc chưa khả dụng'
              : '$label · Nhấn để thích hoặc gỡ; giữ để chọn cảm xúc',
          child: Semantics(
              label: label,
              button: true,
              selected: type != null,
              enabled: enabled,
              excludeSemantics: true,
              onTap: enabled ? tap : null,
              onLongPress: enabled ? () => _choose(context, c) : null,
              onLongPressHint: 'Chọn một trong bảy cảm xúc',
              child: TextButton(
                  onPressed: enabled ? tap : null,
                  onLongPress: enabled ? () => _choose(context, c) : null,
                  style: TextButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: type == null
                          ? CommunityTheme.of(context).textSecondaryColor
                          : CommunityTheme.of(context).primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  child: c?.busy(target) == true
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (type != null)
                              Text(type.emoji,
                                  textScaler: TextScaler.noScaling,
                                  style: const TextStyle(fontSize: 16))
                            else if (iconOnly)
                              const Icon(Icons.thumb_up_outlined, size: 18),
                            if (!iconOnly) ...[
                              if (type != null) const SizedBox(width: 4),
                              Text(label, maxLines: 1),
                            ],
                          ])))));
    }
    return Semantics(
        onLongPressHint: 'Chọn một trong bảy cảm xúc',
        child: PostActionButton(
            icon: Icons.thumb_up_outlined,
            label: type?.label ?? (summary == null ? 'Cảm xúc' : 'Thích'),
            active: type != null,
            loading: c?.busy(target) == true,
            tooltip: summary == null
                ? 'Cảm xúc chưa khả dụng'
                : 'Nhấn để thích hoặc gỡ; giữ để chọn cảm xúc',
            iconWidget: type == null
                ? null
                : Text(type.emoji, style: const TextStyle(fontSize: 16)),
            onLongPress: enabled ? () => _choose(context, c) : null,
            onTap: !enabled ? null : tap));
  }
}

class ReactionSummaryView extends StatelessWidget {
  final ReactionTarget target;
  final ReactionSummary? initial;
  const ReactionSummaryView({super.key, required this.target, this.initial});
  Future<void> _breakdown(BuildContext context, ReactionController c) =>
      showReactorList(context, c, target);

  @override
  Widget build(BuildContext context) {
    final c = ReactionScope.maybeOf(context),
        summary = ReactionScope.maybeOf(context)?.value(target, initial);
    if (summary == null) {
      return Text('Cảm xúc chưa khả dụng',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 12,
              color: CommunityTheme.of(context).textSecondaryColor));
    }
    final top =
        ReactionType.values.where((v) => (summary.counts[v] ?? 0) > 0).toList()
          ..sort((a, b) {
            final count =
                (summary.counts[b] ?? 0).compareTo(summary.counts[a] ?? 0);
            return count == 0 ? a.index.compareTo(b.index) : count;
          });
    return Semantics(
        button: true,
        label: '${summary.totalCount} cảm xúc. Xem chi tiết',
        child: InkWell(
            onTap: c == null ? null : () => _breakdown(context, c),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  if (top.isNotEmpty) ...[
                    Text(top.take(3).map((v) => v.emoji).join(),
                        style: const TextStyle(fontSize: 13)),
                    const SizedBox(width: 5)
                  ],
                  Flexible(
                      child: Text('${summary.totalCount} cảm xúc',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              color: CommunityTheme.of(context)
                                  .textSecondaryColor))),
                ]))));
  }
}
