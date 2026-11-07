import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../comments/presentation/controllers/comment_controller.dart';
import '../controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import '../../../reports/domain/models/report_target_type.dart';
import '../../../reports/presentation/widgets/report_modal_bottom_sheet.dart';

class PostDetailScreen extends StatefulWidget {
  final PostModel post;
  final AuthController authController;
  final PostController postController;
  final CommentController commentController;

  const PostDetailScreen({
    super.key,
    required this.post,
    required this.authController,
    required this.postController,
    required this.commentController,
  });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late PostModel _currentPost;
  final _commentInputController = TextEditingController();
  bool _isLoadingPost = false;
  String? _postErrorMessage;
  bool _isDeletedOrNotFound = false;

  @override
  void initState() {
    super.initState();
    _currentPost = widget.post;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchPostDetail();
    });
  }

  @override
  void dispose() {
    _commentInputController.dispose();
    super.dispose();
  }

  Future<void> _fetchPostDetail() async {
    setState(() {
      _isLoadingPost = true;
      _postErrorMessage = null;
      _isDeletedOrNotFound = false;
    });

    try {
      final latest = await widget.postController.getPostDetail(widget.post.id);
      if (latest != null && mounted) {
        setState(() {
          _currentPost = latest;
          _isLoadingPost = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final errorStr = e.toString();
        final is404 = errorStr.contains('404') ||
            errorStr.contains('NOT_FOUND') ||
            errorStr.contains('Không tìm thấy');
        setState(() {
          _isLoadingPost = false;
          _isDeletedOrNotFound = is404;
          _postErrorMessage = is404
              ? 'Bài viết không tồn tại hoặc đã bị gỡ bỏ.'
              : 'Lỗi tải bài viết: $errorStr';
        });
      }
    }

    if (mounted && !_isDeletedOrNotFound) {
      await widget.commentController.loadComments(_currentPost.id);
    }
  }

  String _resolveImageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = AppConfig.apiBaseUrl.replaceAll('/api/v1', '');
    return '$base$path';
  }

  Future<void> _navigateToEditPost() async {
    final updated = await Navigator.of(context).pushNamed(
      '/edit-post',
      arguments: _currentPost,
    );
    if (updated is PostModel && mounted) {
      setState(() {
        _currentPost = updated;
      });
    }
  }

  Future<void> _confirmDeletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text('Bạn có chắc chắn muốn xóa bài viết này không? Hành động này không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy', style: TextStyle(color: AppTheme.textSecondaryColor)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final success = await widget.postController.deletePost(_currentPost.id);
        if (success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã xóa bài viết thành công')),
          );
          Navigator.of(context).pop(true);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Xóa bài viết thất bại: ${widget.postController.errorMessage ?? "Lỗi không xác định"}'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Lỗi khi xóa bài viết: $e'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    }
  }

  Future<void> _handleSendComment() async {
    if (widget.commentController.isSubmitting) return;

    final text = _commentInputController.text.trim();
    if (text.isEmpty) return;

    final created = await widget.commentController.addComment(
      postId: _currentPost.id,
      text: text,
    );

    if (created != null && mounted) {
      _commentInputController.clear();
      setState(() {
        _currentPost = _currentPost.copyWith(commentCount: _currentPost.commentCount + 1);
      });
      // Sync latest post counts from server
      widget.postController.getPostDetail(_currentPost.id).then((fresh) {
        if (fresh != null && mounted) {
          setState(() => _currentPost = fresh);
        }
      });
    }
  }

  Future<void> _handleToggleLike() async {
    final originalLiked = _currentPost.isLiked;
    final originalCount = _currentPost.likeCount;
    final newLiked = !originalLiked;
    final newCount = newLiked ? originalCount + 1 : (originalCount > 0 ? originalCount - 1 : 0);

    setState(() {
      _currentPost = _currentPost.copyWith(isLiked: newLiked, likeCount: newCount);
    });

    final success = await widget.postController.toggleLike(_currentPost);
    if (!success && mounted) {
      setState(() {
        _currentPost = _currentPost.copyWith(isLiked: originalLiked, likeCount: originalCount);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authController.currentUser;

    if (_isDeletedOrNotFound) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        appBar: AppBar(
          title: const Text('Chi tiết bài viết'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.article_outlined, size: 64, color: Color(0xFF94A3B8)),
                const SizedBox(height: 16),
                const Text(
                  'Bài viết không tồn tại',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Bài viết này có thể đã bị gỡ bỏ hoặc bạn không có quyền truy cập.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Quay lại bảng tin'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        bottom: _isLoadingPost
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppTheme.primaryColor,
                  backgroundColor: Colors.transparent,
                ),
              )
            : null,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, size: 20, color: AppTheme.textPrimaryColor),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primaryColor, width: 2),
              ),
              child: const Center(
                child: Text('C', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Chi tiết bài viết',
              style: TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.mintBackground,
              child: Text(
                (user?.displayName.isNotEmpty ?? false) ? user!.displayName[0].toUpperCase() : 'U',
                style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.primaryColor,
                onRefresh: _fetchPostDetail,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    if (_postErrorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFF87171)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Color(0xFFB91C1C), size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _postErrorMessage!,
                                style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
                              ),
                            ),
                            TextButton(
                              onPressed: _fetchPostDetail,
                              child: const Text('Thử lại', style: TextStyle(color: AppTheme.primaryColor)),
                            ),
                          ],
                        ),
                      ),

                    // Author Header
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppTheme.mintBackground,
                          child: Text(
                            _currentPost.authorDisplayName.isNotEmpty ? _currentPost.authorDisplayName[0].toUpperCase() : 'U',
                            style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 16),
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
                                    _currentPost.authorDisplayName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.check_circle, size: 15, color: AppTheme.primaryColor),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${DateFormatter.timeAgo(_currentPost.createdAt)}${_currentPost.locationName != null ? ' • ${_currentPost.locationName}' : ''}',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                        if (user != null && user.id == _currentPost.authorId)
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_horiz, color: AppTheme.textSecondaryColor),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onSelected: (val) {
                              if (val == 'edit') {
                                _navigateToEditPost();
                              } else if (val == 'delete') {
                                _confirmDeletePost();
                              } else if (val == 'copy') {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Đã sao chép nội dung bài viết')),
                                );
                              } else if (val == 'report') {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Tính năng báo cáo bài viết đang được phát triển')),
                                );
                              }
                            },
                            itemBuilder: (ctx) => [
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
                            ],
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Tính năng theo dõi người dùng đang được phát triển')),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.mintBackground,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Text(
                                    '+ Theo dõi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_horiz, color: AppTheme.textSecondaryColor),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onSelected: (val) {
                                  if (val == 'copy') {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Đã sao chép nội dung bài viết')),
                                    );
                                  } else if (val == 'report') {
                                    ReportModalBottomSheet.show(
                                      context,
                                      targetType: ReportTargetType.post,
                                      targetId: _currentPost.id,
                                      targetAuthorName: _currentPost.authorDisplayName,
                                      targetSnippet: _currentPost.text,
                                    );
                                  }
                                },
                                itemBuilder: (ctx) => const [
                                  PopupMenuItem(
                                    value: 'copy',
                                    child: Row(
                                      children: [
                                        Icon(Icons.copy, size: 18, color: AppTheme.textPrimaryColor),
                                        SizedBox(width: 8),
                                        Text('Sao chép nội dung', style: TextStyle(fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'report',
                                    child: Row(
                                      children: [
                                        Icon(Icons.flag_outlined, size: 18, color: AppTheme.textSecondaryColor),
                                        SizedBox(width: 8),
                                        Text('Báo cáo bài viết', style: TextStyle(fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Post Text
                    Text(
                      _currentPost.text,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Image (if present)
                    if (_currentPost.imageUrl != null && _currentPost.imageUrl!.isNotEmpty)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              _resolveImageUrl(_currentPost.imageUrl!),
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 220,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Center(
                                  child: Icon(Icons.broken_image_outlined, size: 40, color: Color(0xFF94A3B8)),
                                ),
                              ),
                            ),
                          ),
                          if (_currentPost.locationName != null)
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.65),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.location_on, size: 13, color: Colors.white),
                                    const SizedBox(width: 4),
                                    Text(
                                      _currentPost.locationName!,
                                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 14),

                    // Engagement Row (Likes and Comments Count)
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
                          '${_currentPost.likeCount}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pushNamed('/comments', arguments: _currentPost);
                          },
                          child: Text(
                            '${_currentPost.commentCount} bình luận',
                            style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Divider(color: AppTheme.borderColor),
                    const SizedBox(height: 4),

                    // Interaction Action Buttons (Like, Comment, Share)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        InkWell(
                          onTap: _handleToggleLike,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                Icon(
                                  _currentPost.isLiked ? Icons.favorite : Icons.favorite_border,
                                  size: 19,
                                  color: _currentPost.isLiked ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _currentPost.isLiked ? 'Đã thích' : 'Thích',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _currentPost.isLiked ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Navigator.of(context).pushNamed('/comments', arguments: _currentPost);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                Icon(Icons.chat_bubble_outline, size: 18, color: AppTheme.textSecondaryColor),
                                SizedBox(width: 6),
                                Text('Bình luận', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor)),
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
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                Icon(Icons.share_outlined, size: 18, color: AppTheme.textSecondaryColor),
                                SizedBox(width: 6),
                                Text('Chia sẻ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Comments Section Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Bình luận',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.mintBackground,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_currentPost.commentCount}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Comments List (Loaded from API)
                    ListenableBuilder(
                      listenable: widget.commentController,
                      builder: (context, _) {
                        final comments = widget.commentController.comments;
                        final isLoading = widget.commentController.isLoading;

                        if (isLoading && comments.isEmpty) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24.0),
                              child: CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
                            ),
                          );
                        }

                        if (comments.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(24),
                            alignment: Alignment.center,
                            child: const Column(
                              children: [
                                Icon(Icons.chat_bubble_outline, size: 36, color: Color(0xFFCBD5E1)),
                                SizedBox(height: 10),
                                Text(
                                  'Chưa có bình luận nào.',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondaryColor),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Hãy là người đầu tiên chia sẻ ý kiến của bạn!',
                                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                                ),
                              ],
                            ),
                          );
                        }

                        return Column(
                          children: comments.take(5).map((c) => _buildCommentItem(c)).toList(),
                        );
                      },
                    ),

                    if (_currentPost.commentCount > 5) ...[
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () {
                            Navigator.of(context).pushNamed('/comments', arguments: _currentPost);
                          },
                          child: Text(
                            'Xem thêm ${_currentPost.commentCount - 5} bình luận khác',
                            style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom Comment Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceColor,
                border: Border(top: BorderSide(color: AppTheme.borderColor)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: AppTheme.mintBackground,
                    child: Text(
                      (user?.displayName.isNotEmpty ?? false) ? user!.displayName[0].toUpperCase() : 'U',
                      style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentInputController,
                              decoration: const InputDecoration(
                                hintText: 'Viết bình luận của bạn...',
                                hintStyle: TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.symmetric(vertical: 8),
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Bộ chọn biểu cảm đang được phát triển')),
                              );
                            },
                            child: const Icon(Icons.sentiment_satisfied_alt_outlined, size: 20, color: AppTheme.textSecondaryColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ListenableBuilder(
                    listenable: widget.commentController,
                    builder: (context, _) {
                      final isSubmitting = widget.commentController.isSubmitting;
                      return GestureDetector(
                        onTap: isSubmitting ? null : _handleSendComment,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isSubmitting ? const Color(0xFFCBD5E1) : AppTheme.primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: isSubmitting
                              ? const Center(
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  ),
                                )
                              : const Icon(Icons.send, size: 18, color: Colors.white),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentItem(dynamic comment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppTheme.mintBackground,
            child: Text(
              comment.authorDisplayName.isNotEmpty ? comment.authorDisplayName[0].toUpperCase() : 'C',
              style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8FB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        comment.authorDisplayName,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                      ),
                      Text(
                        DateFormatter.timeAgo(comment.createdAt),
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.text,
                    style: const TextStyle(fontSize: 13, height: 1.4, color: AppTheme.textPrimaryColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
