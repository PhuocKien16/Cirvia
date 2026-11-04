import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../posts/domain/models/post_model.dart';
import '../controllers/comment_controller.dart';
import '../models/comment_model.dart';

class CommentsScreen extends StatefulWidget {
  final PostModel post;
  final AuthController authController;
  final CommentController commentController;

  const CommentsScreen({
    super.key,
    required this.post,
    required this.authController,
    required this.commentController,
  });

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final _commentInputController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.commentController.loadComments(widget.post.id);
    });
  }

  @override
  void dispose() {
    _commentInputController.dispose();
    super.dispose();
  }

  Future<void> _handleSendComment() async {
    final text = _commentInputController.text.trim();
    if (text.isEmpty) return;

    final created = await widget.commentController.addComment(
      postId: widget.post.id,
      text: text,
    );

    if (created != null && mounted) {
      _commentInputController.clear();
    }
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
              'Bình luận',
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
              child: ListenableBuilder(
                listenable: widget.commentController,
                builder: (context, _) {
                  final comments = widget.commentController.comments;
                  final isLoading = widget.commentController.isLoading;
                  final errorMessage = widget.commentController.errorMessage;

                  if (isLoading && comments.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
                    );
                  }

                  if (errorMessage != null && comments.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 36, color: Color(0xFFB91C1C)),
                          const SizedBox(height: 8),
                          Text('Lỗi: $errorMessage', style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13)),
                          TextButton(
                            onPressed: () => widget.commentController.loadComments(widget.post.id),
                            child: const Text('Thử lại', style: TextStyle(color: AppTheme.primaryColor)),
                          ),
                        ],
                      ),
                    );
                  }

                  if (comments.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              color: AppTheme.mintBackground,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chat_bubble_outline, size: 28, color: AppTheme.primaryColor),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Chưa có bình luận nào.',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Hãy chia sẻ suy nghĩ của bạn về bài viết này!',
                            style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(16.0),
                    children: [
                      ...comments.map((comment) => _buildCommentCard(comment)),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.auto_awesome, size: 14, color: AppTheme.primaryColor),
                          SizedBox(width: 6),
                          Text(
                            'Đã tải hết bình luận mới nhất',
                            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                },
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
                                hintText: 'Viết bình luận...',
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
                          const SizedBox(width: 8),
                          const Icon(Icons.image_outlined, size: 20, color: AppTheme.textSecondaryColor),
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

  Widget _buildCommentCard(CommentModel comment) {
    final isAuthor = comment.isAuthor;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isAuthor ? const Color(0xFFF0FDF4) : AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAuthor ? AppTheme.primaryColor.withOpacity(0.5) : AppTheme.borderColor,
          width: isAuthor ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppTheme.mintBackground,
                child: Text(
                  comment.authorDisplayName.isNotEmpty ? comment.authorDisplayName[0].toUpperCase() : 'C',
                  style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Text(
                      comment.authorDisplayName,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                    ),
                    if (isAuthor) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Tác giả',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                DateFormatter.timeAgo(comment.createdAt),
                style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            comment.text,
            style: const TextStyle(fontSize: 14, height: 1.45, color: AppTheme.textPrimaryColor),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.favorite_border, size: 15, color: AppTheme.textSecondaryColor),
              const SizedBox(width: 4),
              const Text('Thích', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textSecondaryColor)),
              const SizedBox(width: 16),
              const Text('Trả lời', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.textSecondaryColor)),
              const Spacer(),
              const Icon(Icons.more_horiz, size: 16, color: AppTheme.textSecondaryColor),
            ],
          ),
        ],
      ),
    );
  }
}

