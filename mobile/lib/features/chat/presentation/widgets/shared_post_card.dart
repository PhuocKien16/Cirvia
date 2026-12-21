import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/repositories/chat_share_repository.dart';

class SharedPostCard extends StatelessWidget {
  final SharedPostPreview? preview;
  final bool loading, opening;
  final String? error;
  final VoidCallback? onOpen, onRetry;
  const SharedPostCard(
      {super.key,
      this.preview,
      this.loading = false,
      this.opening = false,
      this.error,
      this.onOpen,
      this.onRetry});
  @override
  Widget build(BuildContext context) {
    final p = preview;
    return Material(
        color: CommunityTheme.of(context).surfaceColor,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: CommunityTheme.of(context).borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: p?.available == true && !loading && !opening ? onOpen : null,
            child: SizedBox(
                width: 250,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!loading &&
                          !opening &&
                          error == null &&
                          p?.available == true &&
                          p?.thumbnailUrl?.isNotEmpty == true)
                        Image.network(_url(p!.thumbnailUrl!),
                            key: ValueKey('${p.messageId}-${p.thumbnailUrl}'),
                            height: 110,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            gaplessPlayback: false,
                            errorBuilder: (_, __, ___) => SizedBox(
                                height: 50,
                                child: Center(
                                    child: Icon(
                                        Icons.image_not_supported_outlined,
                                        color: CommunityTheme.of(context)
                                            .textSecondaryColor)))),
                      Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Icon(Icons.article_outlined,
                                      size: 15,
                                      color: CommunityTheme.of(context)
                                          .primaryColor),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: Text('Bài viết được chia sẻ',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: CommunityTheme.of(context)
                                                  .primaryColor)))
                                ]),
                                const SizedBox(height: 8),
                                if (loading || opening)
                                  LinearProgressIndicator(
                                      minHeight: 2,
                                      color: CommunityTheme.of(context)
                                          .primaryColor)
                                else if (error != null) ...[
                                  Text(error!,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: CommunityTheme.of(context)
                                              .textSecondaryColor)),
                                  TextButton(
                                      onPressed: onRetry,
                                      child: const Text('Thử lại')),
                                ] else if (p?.available != true)
                                  Text('Bài viết không còn khả dụng',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: CommunityTheme.of(context)
                                              .textSecondaryColor))
                                else ...[
                                  Text(p!.authorDisplayName ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: CommunityTheme.of(context)
                                              .textPrimaryColor)),
                                  if (p.textExcerpt?.isNotEmpty == true) ...[
                                    const SizedBox(height: 5),
                                    Text(p.textExcerpt!,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 13,
                                            height: 1.4,
                                            color: CommunityTheme.of(context)
                                                .textPrimaryColor)),
                                  ],
                                  const SizedBox(height: 8),
                                  Text('Xem bài viết',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: CommunityTheme.of(context)
                                              .primaryColor)),
                                ],
                              ])),
                    ]))));
  }

  String _url(String path) => Uri.parse(path).hasScheme
      ? path
      : '${AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '')}$path';
}
