import '../controllers/saved_posts_controller.dart';
import 'post_interaction_bar.dart';
import '../../../reactions/domain/reaction.dart';
import '../../../reactions/presentation/reaction_scope.dart';
import '../../../reactions/presentation/reaction_widgets.dart';
import 'post_media_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/presentation/widgets/author_identity.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../domain/models/post_model.dart';
import '../../../reports/domain/models/report_target_type.dart';
import '../../../reports/presentation/widgets/report_modal_bottom_sheet.dart';

class PostCardWidget extends StatelessWidget {
  final PostModel post;
  final SavedPostsController? bookmarkController;
  final AuthController? authController;
  final VoidCallback onLikeTap;
  final VoidCallback onCommentTap;
  final VoidCallback? onPostTap;
  final int? currentUserId;
  final VoidCallback? onEditTap;
  final VoidCallback? onDeleteTap;

  const PostCardWidget({
    super.key,
    required this.post,
    this.authController,
    this.bookmarkController,
    required this.onLikeTap,
    required this.onCommentTap,
    required this.onPostTap,
    this.currentUserId,
    this.onEditTap,
    this.onDeleteTap,
  });

  Future<void> _copyContent(BuildContext context) async {
    try {
      await Clipboard.setData(ClipboardData(text: post.text));
    } on PlatformException {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Không thể sao chép. Vui lòng thử lại.')));
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sao chép nội dung bài viết')));
  }

  @override
  Widget build(BuildContext context) {
    final isAuthor = currentUserId != null && currentUserId == post.authorId;
    if (post.isHidden && !isAuthor) {
      return const CommunityListState(
        message: 'Nội dung không còn khả dụng.',
        icon: Icons.article_outlined,
      );
    }
    final hasText = post.text.trim().isNotEmpty;
    final timestamp = DateFormatter.timeAgo(post.createdAt);
    final colors = CommunityTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceColor,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.borderSoftColor, width: 0.8),
              bottom: BorderSide(color: colors.borderSoftColor, width: 0.8),
            ),
          ),
          child: InkWell(
            onTap: post.isHidden ? null : onPostTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Author Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                          child: AuthorIdentity(
                        userId: post.authorId,
                        displayName: post.authorDisplayName,
                        avatarId: post.authorAvatarId,
                        authController: authController,
                        subtitle: timestamp.isEmpty ? null : timestamp,
                        radius: 22,
                        avatarBackgroundColor:
                            CommunityTheme.of(context).primarySoft,
                        avatarForegroundColor:
                            CommunityTheme.of(context).primaryColor,
                        subtitleColor:
                            CommunityTheme.of(context).textSecondaryColor,
                        nameStyle: TextStyle(
                          fontSize: 15,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: CommunityTheme.of(context).textPrimaryColor,
                        ),
                      )),
                      PopupMenuButton<String>(
                        tooltip: 'Tùy chọn bài viết',
                        icon: Icon(Icons.more_horiz,
                            color:
                                CommunityTheme.of(context).textSecondaryColor),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onSelected: (val) async {
                          if (val == 'edit') {
                            onEditTap?.call();
                          } else if (val == 'delete') {
                            onDeleteTap?.call();
                          } else if (val == 'copy') {
                            await _copyContent(context);
                          } else if (val == 'report') {
                            ReportModalBottomSheet.show(
                              context,
                              targetType: ReportTargetType.post,
                              targetId: post.id,
                              targetAuthorName: post.authorDisplayName,
                              targetSnippet: post.text,
                            );
                          }
                        },
                        itemBuilder: (ctx) {
                          return [
                            if (isAuthor && !post.isHidden) ...[
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined,
                                        size: 18,
                                        color: CommunityTheme.of(context)
                                            .primaryColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Chỉnh sửa bài viết',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: CommunityTheme.of(context)
                                            .primaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline,
                                        size: 18,
                                        color: CommunityTheme.of(context)
                                            .destructiveColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Xóa bài viết',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: CommunityTheme.of(context)
                                            .destructiveColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            PopupMenuItem(
                              value: 'copy',
                              child: Row(
                                children: [
                                  Icon(Icons.copy,
                                      size: 18,
                                      color: CommunityTheme.of(context)
                                          .textPrimaryColor),
                                  const SizedBox(width: 8),
                                  const Text('Sao chép nội dung',
                                      style: TextStyle(fontSize: 13)),
                                ],
                              ),
                            ),
                            if (!isAuthor && !post.isHidden)
                              PopupMenuItem(
                                value: 'report',
                                child: Row(
                                  children: [
                                    Icon(Icons.flag_outlined,
                                        size: 18,
                                        color: CommunityTheme.of(context)
                                            .textSecondaryColor),
                                    const SizedBox(width: 8),
                                    const Text('Báo cáo bài viết',
                                        style: TextStyle(fontSize: 13)),
                                  ],
                                ),
                              ),
                          ];
                        },
                      ),
                    ],
                  ),
                  if (post.isHidden)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: _HiddenPostNotice(),
                    ),
                  // Post Text
                  if (hasText) ...[
                    const SizedBox(height: 12),
                    Text(
                      post.text,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.52,
                        letterSpacing: -0.1,
                        color: colors.textPrimaryColor,
                      ),
                    ),
                  ],

                  // Shared media surface for Feed, profiles, Saved and Detail.
                  if (post.orderedImageUrls.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    PostMediaCarousel(
                        key: ValueKey(
                            'post-media-${currentUserId ?? authController?.currentUser?.id}-${post.id}'),
                        postId: post.id,
                        imageUrls: post.orderedImageUrls,
                        locationName: post.locationName,
                        authController: authController),
                  ],
                  const SizedBox(height: 14),

                  // Engagement Counter Summary Row
                  Row(
                    children: [
                      Expanded(
                        child: ReactionScope.maybeOf(context) != null &&
                                !post.isHidden
                            ? ReactionSummaryView(
                                key: ValueKey('like-count-${post.id}'),
                                target: ReactionTarget(post.id),
                                initial: post.reactionSummary)
                            : Text(
                                '${post.likeCount} lượt thích',
                                key: ValueKey('like-count-${post.id}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.3,
                                  color: CommunityTheme.of(context)
                                      .textSecondaryColor,
                                ),
                              ),
                      ),
                      Expanded(
                          child: Text(
                        '${post.commentCount} bình luận',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: CommunityTheme.of(context).textSecondaryColor,
                        ),
                      )),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Divider(
                      color: colors.dark
                          ? colors.dividerColor
                          : colors.borderSoftColor,
                      height: 1),
                  const SizedBox(height: 2),

                  if (!post.isHidden)
                    PostInteractionBar(
                        post: post,
                        onLike: onLikeTap,
                        onComment: onCommentTap,
                        savedPosts: bookmarkController),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HiddenPostNotice extends StatelessWidget {
  const _HiddenPostNotice();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CommunityTheme.of(context).primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.visibility_off_outlined,
                size: 20, color: CommunityTheme.of(context).primaryColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Đã ẩn',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: CommunityTheme.of(context).textPrimaryColor)),
                  const SizedBox(height: 4),
                  Text(
                    'Bài viết không hiển thị công khai. Hiện chưa thể chỉnh sửa bài viết đang bị ẩn.',
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: CommunityTheme.of(context).textSecondaryColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
