import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../stories/domain/story_models.dart';

class StoryReplyCard extends StatelessWidget {
  final String body;
  final StoryReplyPreview? preview;
  final bool loading, opening;
  final String? error;
  final VoidCallback onOpen;
  final VoidCallback? onRetry;
  const StoryReplyCard(
      {super.key,
      required this.body,
      required this.onOpen,
      this.preview,
      this.loading = false,
      this.opening = false,
      this.error,
      this.onRetry});
  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context), story = preview?.story;
    return Container(
        key: const ValueKey('story-reply-card'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: colors.surfaceColor,
            border: Border.all(color: colors.borderColor),
            borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
              onTap: story != null && !opening ? onOpen : null,
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (loading || opening)
                  const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Icon(Icons.amp_stories_outlined, color: colors.primaryColor),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          loading
                              ? 'Đang kiểm tra tin...'
                              : story == null
                                  ? 'Tin đã hết hạn hoặc không còn khả dụng'
                                  : 'Tin của ${story.author.displayName}',
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimaryColor)),
                      if (story != null)
                        Text(story.media.video ? 'Tin video' : 'Tin ảnh',
                            style: TextStyle(
                                fontSize: 12,
                                color: colors.textSecondaryColor)),
                      if (story?.caption != null)
                        Text(story!.caption!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.textSecondaryColor)),
                    ])),
              ])),
          if (error != null && onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Kiểm tra lại')),
          const SizedBox(height: 10),
          Text(body, style: TextStyle(color: colors.textPrimaryColor)),
        ]));
  }
}
