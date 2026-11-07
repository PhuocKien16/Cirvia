import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../domain/models/post_model.dart';
import '../../../reports/domain/models/report_target_type.dart';
import '../../../reports/presentation/widgets/report_modal_bottom_sheet.dart';

class PostCardWidget extends StatelessWidget {
  final PostModel post;
  final VoidCallback onLikeTap;
  final VoidCallback onCommentTap;
  final VoidCallback onPostTap;
  final int? currentUserId;
  final VoidCallback? onEditTap;
  final VoidCallback? onDeleteTap;

  const PostCardWidget({
    super.key,
    required this.post,
    required this.onLikeTap,
    required this.onCommentTap,
    required this.onPostTap,
    this.currentUserId,
    this.onEditTap,
    this.onDeleteTap,
  });

  String _resolveImageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    // Convert relative backend path (e.g. /uploads/xxx.jpg) to absolute URL
    final base = AppConfig.apiBaseUrl.replaceAll('/api/v1', '');
    return '$base$path';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: onPostTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Author Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppTheme.mintBackground,
                    child: Text(
                      post.authorDisplayName.isNotEmpty
                          ? post.authorDisplayName[0].toUpperCase()
                          : 'U',
                      style: const TextStyle(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              post.authorDisplayName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified,
                              size: 16,
                              color: AppTheme.primaryColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${DateFormatter.timeAgo(post.createdAt)}${post.locationName != null ? ' · ${post.locationName}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz, color: AppTheme.textSecondaryColor),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onSelected: (val) {
                      if (val == 'edit') {
                        onEditTap?.call();
                      } else if (val == 'delete') {
                        onDeleteTap?.call();
                      } else if (val == 'copy') {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã sao chép nội dung bài viết')),
                        );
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
                      final isAuthor = currentUserId != null && currentUserId == post.authorId;
                      return [
                        if (isAuthor) ...[
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18, color: AppTheme.primaryColor),
                                SizedBox(width: 8),
                                Text(
                                  'Chỉnh sửa bài viết',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                                SizedBox(width: 8),
                                Text(
                                  'Xóa bài viết',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFEF4444),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const PopupMenuItem(
                          value: 'copy',
                          child: Row(
                            children: [
                              Icon(Icons.copy, size: 18, color: AppTheme.textPrimaryColor),
                              SizedBox(width: 8),
                              Text('Sao chép nội dung', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        if (!isAuthor)
                          const PopupMenuItem(
                            value: 'report',
                            child: Row(
                              children: [
                                Icon(Icons.flag_outlined, size: 18, color: AppTheme.textSecondaryColor),
                                SizedBox(width: 8),
                                Text('Báo cáo bài viết', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                      ];
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Post Text
              Text(
                post.text,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: AppTheme.textPrimaryColor,
                ),
              ),

              // Post Image
              if (post.imageUrl != null && post.imageUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        _resolveImageUrl(post.imageUrl!),
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 160,
                          color: AppTheme.dividerColor,
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image, color: AppTheme.textSecondaryColor),
                        ),
                      ),
                    ),
                    if (post.locationName != null && post.locationName!.isNotEmpty)
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on, size: 13, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                post.locationName!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),

              // Engagement Counter Summary Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppTheme.primaryColor,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.favorite, size: 12, color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.likeCount} lượt thích',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${post.commentCount} bình luận',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(color: AppTheme.dividerColor, height: 1),
              const SizedBox(height: 6),

              // Actions Row (Thích, Bình luận, Chia sẻ)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  InkWell(
                    onTap: onLikeTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            post.isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 18,
                            color: post.isLiked ? const Color(0xFFEF4444) : AppTheme.textSecondaryColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            post.isLiked ? 'Đã thích' : 'Thích',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: post.isLiked ? const Color(0xFFEF4444) : AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: onCommentTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: const Row(
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 18, color: AppTheme.textSecondaryColor),
                          SizedBox(width: 6),
                          Text(
                            'Bình luận',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Tính năng chia sẻ đang được phát triển')),
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: const Row(
                        children: [
                          Icon(Icons.share_outlined, size: 18, color: AppTheme.textSecondaryColor),
                          SizedBox(width: 6),
                          Text(
                            'Chia sẻ',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

