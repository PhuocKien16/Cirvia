import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../posts/domain/models/post_model.dart';
import '../controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import '../../../reports/domain/models/report_target_type.dart';
import '../../../reports/presentation/widgets/report_modal_bottom_sheet.dart';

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
  final _focusNode = FocusNode();
  CommentModel? _replyingToComment;
  String? _replyTargetAuthorName;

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
    _focusNode.dispose();
    super.dispose();
  }

  void _onReplyTap(CommentModel comment, List<CommentModel> allComments) {
    CommentModel targetParent;
    if (comment.parentCommentId != null) {
      // Replying to a reply -> flatten to level 1 parent
      targetParent = allComments.firstWhere(
        (c) => c.id == comment.parentCommentId,
        orElse: () => comment,
      );
    } else {
      targetParent = comment;
    }

    setState(() {
      _replyingToComment = targetParent;
      _replyTargetAuthorName = comment.authorDisplayName;
    });

    final mention = '@${comment.authorDisplayName} ';
    if (!_commentInputController.text.startsWith(mention)) {
      _commentInputController.text = '$mention${_commentInputController.text}';
      _commentInputController.selection = TextSelection.fromPosition(
        TextPosition(offset: _commentInputController.text.length),
      );
    }
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyingToComment = null;
      _replyTargetAuthorName = null;
    });
  }

  Future<void> _handleSendComment() async {
    if (widget.commentController.isSubmitting) return;

    final text = _commentInputController.text.trim();
    if (text.isEmpty) return;

    final created = await widget.commentController.addComment(
      postId: widget.post.id,
      text: text,
      parentCommentId: _replyingToComment?.id,
    );

    if (created != null && mounted) {
      _commentInputController.clear();
      _cancelReply();
    }
  }

  Future<void> _confirmDeleteComment(CommentModel comment) async {
    final isParent = comment.parentCommentId == null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          isParent
              ? 'Bạn có chắc chắn muốn xóa bình luận này? Các câu trả lời thuộc bình luận này cũng sẽ bị xóa.'
              : 'Bạn có chắc chắn muốn xóa câu trả lời này không?',
        ),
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
      final success = await widget.commentController.deleteComment(
        postId: widget.post.id,
        commentId: comment.id,
      );

      if (success && mounted) {
        if (_replyingToComment?.id == comment.id) {
          _cancelReply();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bình luận thành công')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Xóa bình luận thất bại: ${widget.commentController.errorMessage ?? "Lỗi không xác định"}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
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
              child: RefreshIndicator(
                color: AppTheme.primaryColor,
                onRefresh: () => widget.commentController.loadComments(widget.post.id),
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
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline, size: 40, color: Color(0xFFEF4444)),
                              const SizedBox(height: 12),
                              Text(
                                'Lỗi tải bình luận: $errorMessage',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFFEF4444), fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () => widget.commentController.loadComments(widget.post.id),
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (comments.isEmpty) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Container(
                            margin: const EdgeInsets.all(32),
                            padding: const EdgeInsets.all(28),
                            alignment: Alignment.center,
                            child: const Column(
                              children: [
                                Icon(Icons.chat_bubble_outline, size: 48, color: Color(0xFFCBD5E1)),
                                SizedBox(height: 14),
                                Text(
                                  'Chưa có bình luận nào.',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Hãy là người đầu tiên tham gia thảo luận về bài viết này!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }

                    // Group comments into parent comments and one-level replies
                    final topLevel = comments.where((c) => c.parentCommentId == null).toList();
                    final replies = comments.where((c) => c.parentCommentId != null).toList();

                    return ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16.0),
                      itemCount: topLevel.length + 1,
                      itemBuilder: (context, index) {
                        if (index == topLevel.length) {
                          // Footer
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.auto_awesome, size: 14, color: AppTheme.primaryColor),
                                SizedBox(width: 6),
                                Text(
                                  'Đã tải hết bình luận mới nhất',
                                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                                ),
                              ],
                            ),
                          );
                        }

                        final parent = topLevel[index];
                        final childReplies = replies.where((r) => r.parentCommentId == parent.id).toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCommentCard(parent, comments, currentUserId: user?.id),
                            // Render one-level replies
                            ...childReplies.map((reply) => Padding(
                              padding: const EdgeInsets.only(left: 36.0, bottom: 8.0),
                              child: _buildCommentCard(reply, comments, isReply: true, currentUserId: user?.id),
                            )),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),

            // Replying banner
            if (_replyingToComment != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFFE5FFF4),
                child: Row(
                  children: [
                    const Icon(Icons.reply, size: 16, color: AppTheme.primaryColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Đang trả lời ${_replyTargetAuthorName ?? _replyingToComment!.authorDisplayName}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _cancelReply,
                      child: const Icon(Icons.close, size: 16, color: AppTheme.textSecondaryColor),
                    ),
                  ],
                ),
              ),

            // Bottom Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceColor,
                border: Border(top: BorderSide(color: AppTheme.borderColor)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppTheme.mintBackground,
                    child: Text(
                      (user?.displayName.isNotEmpty ?? false) ? user!.displayName[0].toUpperCase() : 'U',
                      style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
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
                              focusNode: _focusNode,
                              decoration: InputDecoration(
                                hintText: _replyingToComment != null
                                    ? 'Trả lời ${_replyTargetAuthorName ?? _replyingToComment!.authorDisplayName}...'
                                    : 'Viết bình luận...',
                                hintStyle: const TextStyle(fontSize: 13.5, color: AppTheme.textSecondaryColor),
                                border: InputBorder.none,
                                isDense: true,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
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

  Widget _buildCommentCard(
    CommentModel comment,
    List<CommentModel> allComments, {
    bool isReply = false,
    int? currentUserId,
  }) {
    final isPostAuthor = comment.isAuthor;
    final isCommentAuthor = currentUserId != null && currentUserId == comment.authorId;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPostAuthor ? const Color(0xFFF0FDF4) : (isReply ? const Color(0xFFF8FAFC) : AppTheme.surfaceColor),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPostAuthor ? AppTheme.primaryColor.withOpacity(0.4) : AppTheme.borderColor,
          width: isPostAuthor ? 1.5 : 1,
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
                radius: isReply ? 14 : 16,
                backgroundColor: AppTheme.mintBackground,
                child: Text(
                  comment.authorDisplayName.isNotEmpty ? comment.authorDisplayName[0].toUpperCase() : 'C',
                  style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: isReply ? 11 : 12),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Text(
                      comment.authorDisplayName,
                      style: TextStyle(
                        fontSize: isReply ? 13 : 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    if (isPostAuthor) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Tác giả',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                DateFormatter.timeAgo(comment.createdAt),
                style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment.text,
            style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppTheme.textPrimaryColor),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              InkWell(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tính năng thích bình luận đang được phát triển')),
                  );
                },
                child: const Row(
                  children: [
                    Icon(Icons.favorite_border, size: 14, color: AppTheme.textSecondaryColor),
                    SizedBox(width: 4),
                    Text('Thích', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.textSecondaryColor)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              InkWell(
                onTap: () => _onReplyTap(comment, allComments),
                child: const Row(
                  children: [
                    Icon(Icons.reply, size: 14, color: AppTheme.primaryColor),
                    SizedBox(width: 4),
                    Text(
                      'Trả lời',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.primaryColor),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, size: 15, color: AppTheme.textSecondaryColor),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onSelected: (val) {
                  if (val == 'delete') {
                    _confirmDeleteComment(comment);
                  } else if (val == 'report') {
                    ReportModalBottomSheet.show(
                      context,
                      targetType: ReportTargetType.comment,
                      targetId: comment.id,
                      targetAuthorName: comment.authorDisplayName,
                      targetSnippet: comment.text,
                    );
                  }
                },
                itemBuilder: (ctx) => [
                  if (isCommentAuthor)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 16, color: Color(0xFFEF4444)),
                          SizedBox(width: 8),
                          Text(
                            'Xóa bình luận',
                            style: TextStyle(fontSize: 13, color: Color(0xFFEF4444), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  if (!isCommentAuthor)
                    const PopupMenuItem(
                      value: 'report',
                      child: Row(
                        children: [
                          Icon(Icons.flag_outlined, size: 16, color: AppTheme.textSecondaryColor),
                          SizedBox(width: 8),
                          Text('Báo cáo bình luận', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
