import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../shared/theme/community_theme.dart';
import '../domain/reaction.dart';
import 'reaction_controller.dart';
import 'reaction_scope.dart';
import 'reactor_list_sheet.dart';

List<ReactionType> commentReactionTypes(ReactionSummary summary) => ReactionType
    .values
    .where((type) => (summary.counts[type] ?? 0) > 0)
    .toList()
  ..sort((a, b) {
    final count = (summary.counts[b] ?? 0).compareTo(summary.counts[a] ?? 0);
    return count == 0 ? a.index.compareTo(b.index) : count;
  });

String commentReactionCount(int count) =>
    count < 1000 ? '$count' : NumberFormat.compact(locale: 'vi').format(count);

class CommentReactionSummary extends StatelessWidget {
  final ReactionTarget target;
  final ReactionSummary? initial;
  const CommentReactionSummary({super.key, required this.target, this.initial});

  @override
  Widget build(BuildContext context) {
    final controller = ReactionScope.maybeOf(context);
    final summary = controller?.value(target, initial);
    if (summary == null || summary.totalCount == 0) {
      return const SizedBox.shrink();
    }
    final types = commentReactionTypes(summary).take(2).toList();
    final onOpen =
        controller!.busy(target) ? null : () => _open(context, controller);
    return Semantics(
        label: '${summary.totalCount} lượt bày tỏ cảm xúc, xem danh sách',
        button: true,
        enabled: onOpen != null,
        excludeSemantics: true,
        onTap: onOpen,
        child: Tooltip(
            message: '${summary.totalCount} lượt bày tỏ cảm xúc, xem danh sách',
            child: InkWell(
                onTap: onOpen,
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                    height: 44,
                    child: Center(
                        child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 5),
                            decoration: BoxDecoration(
                                color: CommunityTheme.of(context)
                                    .receivedMessageColor,
                                borderRadius: BorderRadius.circular(18)),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(
                                  width: types.length == 1 ? 16 : 28,
                                  height: 20,
                                  child: Stack(children: [
                                    for (var index = 0;
                                        index < types.length;
                                        index++)
                                      Positioned(
                                          left: index * 12.0,
                                          top: 0,
                                          child: Text(types[index].emoji,
                                              textScaler: TextScaler.noScaling,
                                              style: const TextStyle(
                                                  fontSize: 14, height: 1.3)))
                                  ])),
                              const SizedBox(width: 4),
                              Flexible(
                                  child: Text(
                                      commentReactionCount(summary.totalCount),
                                      textScaler:
                                          MediaQuery.textScalerOf(context)
                                              .clamp(maxScaleFactor: 1.3),
                                      maxLines: 1,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: CommunityTheme.of(context)
                                              .textSecondaryColor))),
                            ])))))));
  }

  Future<void> _open(BuildContext context, ReactionController controller) =>
      showReactorList(context, controller, target);
}
