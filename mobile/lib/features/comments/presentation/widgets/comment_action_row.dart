import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../reactions/domain/reaction.dart';
import '../../../reactions/presentation/reaction_scope.dart';
import '../../../reactions/presentation/reaction_widgets.dart';
import '../../../reactions/presentation/comment_reaction_summary.dart';

/// One shared action line for both root comments and their existing replies.
class CommentActionRow extends StatelessWidget {
  final ReactionTarget target;
  final ReactionSummary? initial;
  final VoidCallback? onReply;
  final Widget menu;
  const CommentActionRow(
      {super.key,
      required this.target,
      this.initial,
      required this.onReply,
      required this.menu});

  double _textWidth(BuildContext context, String text, TextScaler scaler) {
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        textDirection: Directionality.of(context),
        textScaler: scaler)
      ..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final controller = ReactionScope.maybeOf(context);
        final summary = controller?.value(target, initial);
        final type = summary?.myReaction;
        final scaler = MediaQuery.textScalerOf(context);
        final showSummary = summary != null && summary.totalCount > 0;
        final summaryWidth = showSummary
            ? math.max(
                44.0,
                _textWidth(context, commentReactionCount(summary.totalCount),
                        scaler.clamp(maxScaleFactor: 1.3)) +
                    (commentReactionTypes(summary).length > 1 ? 44 : 32))
            : 0.0;
        const menuWidth = 44.0;
        final replyWidth = math.min(
            math.max(44.0, _textWidth(context, 'Trả lời', scaler) + 8),
            math.max(
                44.0,
                constraints.maxWidth -
                    summaryWidth -
                    menuWidth -
                    (controller == null ? 0 : 44)));
        final labelWidth = math.max(
            44.0,
            _textWidth(context, type?.label ?? 'Thích', scaler) +
                (type == null ? 8 : 28));
        final iconOnly = labelWidth >
            constraints.maxWidth - replyWidth - summaryWidth - menuWidth;
        return Row(children: [
          if (controller != null)
            SizedBox(
                width: iconOnly ? 44 : labelWidth,
                child: ReactionButton(
                    key: ValueKey('comment-reaction-${target.commentId}'),
                    target: target,
                    initial: initial,
                    compact: true,
                    iconOnly: iconOnly)),
          SizedBox(
              width: replyWidth,
              height: 44,
              child: TextButton(
                  onPressed: onReply,
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      foregroundColor: CommunityTheme.of(context).primaryColor,
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                  child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Trả lời', maxLines: 1)))),
          const Spacer(),
          if (showSummary)
            SizedBox(
                width: summaryWidth,
                child: CommentReactionSummary(
                    key: ValueKey('comment-summary-${target.commentId}'),
                    target: target,
                    initial: initial)),
          SizedBox(width: menuWidth, height: 44, child: Center(child: menu)),
        ]);
      });
}
