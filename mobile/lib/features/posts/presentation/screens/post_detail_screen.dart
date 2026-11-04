import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../comments/presentation/controllers/comment_controller.dart';
import '../controllers/post_controller.dart';
import '../models/post_model.dart';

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

  @override
  void initState() {
    super.initState();
    _currentPost = widget.post;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.commentController.loadComments(_currentPost.id);
    });
  }

  @override
  void dispose() {
    _commentInputController.dispose();
    super.dispose();
  }

  String _resolveImageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = AppConfig.apiBaseUrl.replaceAll('/api/v1', '');
    return '$base$path';
  }

  Future<void> _handleSendComment() async {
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
    }
  }

  Future<void> _handleToggleLike() async {
    await widget.postController.toggleLike(_currentPost);
    // Refresh local post detail state from controller
    final updated = widget.postController.posts.firstWhere(
      (p) => p.id == _currentPost.id,
      orElse: () => _currentPost,
    );
    if (mounted) setState(() => _currentPost = updated);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authController.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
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
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // Author Info Row
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppTheme.mintBackground,
                        child: Text(
                          _currentPost.authorDisplayName.isNotEmpty
                              ? _currentPost.authorDisplayName[0].toUpperCase()
                              : 'U',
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
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.verified, size: 16, color: AppTheme.primaryColor),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${DateFormatter.timeAgo(_currentPost.createdAt)}${_currentPost.locationName != null ? ' · ${_currentPost.locationName}' : ''}',
                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                            ),
                          ],
                        ),
                      ),
                      Container(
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

                  // Post Image
                  if (_currentPost.imageUrl != null && _currentPost.imageUrl!.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            _resolveImageUrl(_currentPost.imageUrl!),
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              height: 180,
                              color: AppTheme.dividerColor,
                              alignment: Alignment.center,
                              child: const Icon(Icons.broken_image, color: AppTheme.textSecondaryColor),
                            ),
                          ),
                        ),
                        if (_currentPost.locationName != null && _currentPost.locationName!.isNotEmpty)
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
                                    _currentPost.locationName!,
                                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Metrics Summary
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
                            '${_currentPost.likeCount}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                          ),
                        ],
                      ),
                      Text(
                        '${_currentPost.commentCount} bình luận · 5 chia sẻ',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(color: AppTheme.dividerColor, height: 1),
                  const SizedBox(height: 8),

                  // Action Buttons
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
                                size: 18,
                                color: _currentPost.isLiked ? const Color(0xFFEF4444) : AppTheme.textSecondaryColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _currentPost.isLiked ? 'Đã thích' : 'Thích',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _currentPost.isLiked ? const Color(0xFFEF4444) : AppTheme.textSecondaryColor,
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
                        onTap: () {},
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
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: const Text('Phù hợp nhất ▾', style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Comments List preview
                  ListenableBuilder(
                    listenable: widget.commentController,
                    builder: (context, _) {
                      final comments = widget.commentController.comments;
                      final isLoading = widget.commentController.isLoading;

                      if (isLoading) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
                          ),
                        );
                      }

                      if (comments.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(24),
                          alignment: Alignment.center,
                          child: const Text(
                            'Chưa có bình luận nào. Hãy gửi lời bình luận đầu tiên!',
                            style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                          ),
                        );
                      }

                      return Column(
                        children: comments.map((comment) => _buildCommentItem(comment)).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),

            // Bottom Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          const Icon(Icons.sentiment_satisfied_alt_outlined, size: 20, color: AppTheme.textSecondaryColor),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _handleSendComment,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppTheme.primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send, size: 18, color: Colors.white),
                    ),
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

