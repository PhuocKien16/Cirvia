import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../profile/presentation/widgets/author_identity.dart';
import '../../../reports/domain/models/report_target_type.dart';
import '../../../reports/presentation/widgets/report_modal_bottom_sheet.dart';
import '../../domain/models/comment_model.dart';
import '../controllers/comment_controller.dart';
import '../../../reactions/domain/reaction.dart';
import 'comment_action_row.dart';
import '../../../../shared/widgets/unicode_emoji_picker.dart';

/// The existing complete, viewer-filtered comment response includes one-level
/// replies. Grouping that response here needs no per-thread requests or counts.
class InlinePostDiscussion extends StatefulWidget {
  final int postId, commentCount;
  final AuthController authController;
  final CommentController controller;
  final Widget postContent;
  final bool initialLoading, showComments;
  final Future<void> Function() onRefresh, onCommentsChanged;
  const InlinePostDiscussion(
      {super.key,
      required this.postId,
      required this.commentCount,
      required this.authController,
      required this.controller,
      required this.postContent,
      required this.initialLoading,
      required this.onRefresh,
      required this.onCommentsChanged,
      this.showComments = false});
  @override
  State<InlinePostDiscussion> createState() => InlinePostDiscussionState();
}

class InlinePostDiscussionState extends State<InlinePostDiscussion> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _anchor = GlobalKey();
  final _scroll = ScrollController();
  final _expanded = <int>{};
  final _deleting = <int>{};
  CommentModel? _reply;
  bool _anchored = false;
  bool _actionError = false;
  bool _showEmoji = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_loadStarted);
  }

  void _loadStarted() {
    if (widget.controller.isLoading) _actionError = false;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_loadStarted);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void scrollToComments() {
    final target = _anchor.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          alignment: 0, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> _send() async {
    if (widget.controller.isSubmitting || _input.text.trim().isEmpty) return;
    final target = _reply;
    _actionError = true;
    final created = await widget.controller.addComment(
        postId: widget.postId,
        text: _input.text.trim(),
        parentCommentId: target?.id);
    if (!mounted) return;
    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.controller.errorMessage ??
              'Không thể gửi bình luận. Vui lòng thử lại.')));
      return;
    }
    setState(() {
      if (created.parentCommentId != null) {
        _expanded.add(created.parentCommentId!);
      }
      _input.clear();
      _reply = null;
    });
    await widget.onCommentsChanged();
  }

  void _startReply(CommentModel comment) {
    // Send the actual clicked target ID: the server checks its author before
    // flattening replies to one level (including blocks on reply authors).
    setState(() {
      _reply = comment;
      _showEmoji = false;
      _expanded.add(comment.parentCommentId ?? comment.id);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  Future<void> _delete(CommentModel comment) async {
    if (_deleting.contains(comment.id)) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Xác nhận xóa'),
                content: Text(comment.parentCommentId == null
                    ? 'Xóa bình luận này và các câu trả lời thuộc bình luận?'
                    : 'Bạn có chắc chắn muốn xóa câu trả lời này không?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Hủy')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(
                          backgroundColor:
                              CommunityTheme.of(context).errorColor),
                      child: const Text('Xóa'))
                ]));
    if (confirmed != true || !mounted || !_deleting.add(comment.id)) return;
    setState(() {});
    _actionError = true;
    final success = await widget.controller
        .deleteComment(postId: widget.postId, commentId: comment.id);
    if (!mounted) return;
    setState(() {
      _deleting.remove(comment.id);
      if (success &&
          (_reply?.id == comment.id || _reply?.parentCommentId == comment.id)) {
        _reply = null;
      }
    });
    if (success) {
      await widget.onCommentsChanged();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.controller.errorMessage ??
              'Không thể xóa bình luận. Vui lòng thử lại.')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final comments =
            c.comments.where((item) => item.postId == widget.postId).toList();
        final roots = comments.where((item) => item.parentCommentId == null);
        final replies = <int, List<CommentModel>>{};
        for (final item in comments) {
          if (item.parentCommentId != null) {
            (replies[item.parentCommentId!] ??= []).add(item);
          }
        }
        if (widget.showComments && !widget.initialLoading && !_anchored) {
          _anchored = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) scrollToComments();
          });
        }
        return Column(children: [
          Expanded(
              child: RefreshIndicator(
                  onRefresh: widget.onRefresh,
                  child: SingleChildScrollView(
                      key: const ValueKey('post-detail-scroll'),
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            widget.postContent,
                            Padding(
                                key: _anchor,
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 12),
                                child: Text(
                                    'Bình luận (${widget.commentCount})',
                                    key: const ValueKey(
                                        'inline-comments-heading'),
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: CommunityTheme.of(context)
                                            .textPrimaryColor))),
                            if (widget.initialLoading ||
                                (c.isLoading && comments.isEmpty))
                              const CommunityListState(
                                  message: 'Đang tải bình luận', loading: true)
                            else ...[
                              if (c.errorMessage != null && !_actionError)
                                CommunityListState(
                                    message: c.errorMessage!,
                                    icon: Icons.wifi_off_outlined,
                                    onRetry: () => widget.controller
                                        .loadComments(widget.postId)),
                              if (comments.isEmpty && c.errorMessage == null)
                                const CommunityListState(
                                    message: 'Chưa có bình luận nào',
                                    icon: Icons.chat_bubble_outline,
                                    description:
                                        'Chia sẻ ý kiến của bạn về bài viết.'),
                              for (final root in roots)
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _tile(root),
                                          if (replies[root.id]?.isNotEmpty ??
                                              false) ...[
                                            Align(
                                                alignment: Alignment.centerLeft,
                                                child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            left: 8),
                                                    child: TextButton.icon(
                                                        key: ValueKey(
                                                            'reply-toggle-${root.id}'),
                                                        style: TextButton.styleFrom(
                                                            padding: const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 4),
                                                            minimumSize:
                                                                const Size(
                                                                    0, 36),
                                                            textStyle: const TextStyle(
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600)),
                                                        onPressed:
                                                            () => setState(() {
                                                                  if (!_expanded
                                                                      .add(root
                                                                          .id)) {
                                                                    _expanded
                                                                        .remove(
                                                                            root.id);
                                                                  }
                                                                }),
                                                        icon: Icon(_expanded.contains(root.id) ? Icons.expand_less_rounded : Icons.subdirectory_arrow_right_rounded,
                                                            size: 18),
                                                        label: Text(_expanded
                                                                .contains(root.id)
                                                            ? 'Ẩn câu trả lời'
                                                            : 'Xem ${replies[root.id]!.length} câu trả lời')))),
                                            if (_expanded.contains(root.id))
                                              Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          left: 20, top: 4),
                                                  child: DecoratedBox(
                                                      decoration: BoxDecoration(
                                                          border: Border(
                                                              left: BorderSide(
                                                                  color: CommunityTheme.of(
                                                                          context)
                                                                      .primarySoft,
                                                                  width: 2))),
                                                      child: Padding(
                                                          padding:
                                                              const EdgeInsets.only(
                                                                  left: 12),
                                                          child: Column(
                                                              children: [for (final reply in replies[root.id]!) _tile(reply, isReply: true)])))),
                                          ],
                                          Divider(
                                              height: 16,
                                              color: CommunityTheme.of(context)
                                                      .dark
                                                  ? CommunityTheme.of(context)
                                                      .dividerColor
                                                  : CommunityTheme.of(context)
                                                      .borderSoftColor),
                                        ])),
                            ],
                            const SizedBox(height: 16),
                          ])))),
          _composer(),
        ]);
      });

  Widget _tile(CommentModel comment, {bool isReply = false}) {
    final own = widget.authController.currentUser?.id == comment.authorId;
    final busy = _deleting.contains(comment.id);
    final colors = CommunityTheme.of(context);
    return Container(
        key: ValueKey('inline-comment-${comment.id}'),
        margin: EdgeInsets.only(bottom: isReply ? 8 : 4),
        padding: EdgeInsets.fromLTRB(isReply ? 4 : 0, isReply ? 4 : 6, 0, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AuthorIdentity(
              userId: comment.authorId,
              displayName: comment.authorDisplayName,
              avatarId: comment.authorAvatarId,
              authController: widget.authController,
              radius: isReply ? 15 : 18,
              avatarBackgroundColor: colors.primarySoft,
              avatarForegroundColor: colors.primaryColor,
              subtitleColor: colors.textSecondaryColor,
              subtitle:
                  '${comment.isAuthor ? 'Tác giả · ' : ''}${DateFormatter.timeAgo(comment.createdAt)}',
              nameStyle: TextStyle(
                  fontSize: isReply ? 13.5 : 14,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimaryColor)),
          const SizedBox(height: 6),
          Padding(
              padding: const EdgeInsets.only(left: 4, right: 4),
              child: Text(comment.text,
                  style: TextStyle(
                      fontSize: 14.5,
                      height: 1.48,
                      color: colors.textPrimaryColor))),
          CommentActionRow(
            key: ValueKey('comment-actions-${comment.id}'),
            target: ReactionTarget(widget.postId, comment.id),
            initial: comment.reactionSummary,
            onReply: busy ? null : () => _startReply(comment),
            menu: busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : PopupMenuButton<String>(
                    tooltip: 'Tùy chọn bình luận',
                    icon: Icon(Icons.more_horiz,
                        color: CommunityTheme.of(context).textSecondaryColor),
                    onSelected: (value) {
                      if (value == 'delete') {
                        _delete(comment);
                      } else {
                        ReportModalBottomSheet.show(context,
                            targetType: ReportTargetType.comment,
                            targetId: comment.id,
                            targetAuthorName: comment.authorDisplayName,
                            targetSnippet: comment.text);
                      }
                    },
                    itemBuilder: (_) => [
                          PopupMenuItem(
                              value: own ? 'delete' : 'report',
                              child: Text(
                                  own ? 'Xóa bình luận' : 'Báo cáo bình luận'))
                        ]),
          ),
        ]));
  }

  void _toggleEmoji() {
    setState(() => _showEmoji = !_showEmoji);
    if (_showEmoji) {
      _focus.unfocus();
    } else {
      _focus.requestFocus();
    }
  }

  Widget _composer() {
    final colors = CommunityTheme.of(context);
    return Container(
        key: const ValueKey('inline-comment-composer'),
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(
            color: colors.surfaceColor,
            border: Border(
                top: BorderSide(
                    color: colors.dark
                        ? colors.borderColor
                        : colors.borderSoftColor))),
        child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_reply != null)
                Row(children: [
                  Expanded(
                      child: Text('Trả lời ${_reply!.authorDisplayName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: colors.primaryDarkColor))),
                  IconButton(
                      tooltip: 'Hủy trả lời',
                      onPressed: widget.controller.isSubmitting
                          ? null
                          : () => setState(() => _reply = null),
                      icon: const Icon(Icons.close_rounded, size: 20))
                ]),
              Row(
                  key: const ValueKey('inline-composer-input-row'),
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ProfileAvatar(
                        displayName:
                            widget.authController.currentUser?.displayName ??
                                '',
                        avatarId: widget.authController.currentUser?.avatarId,
                        radius: 18,
                        backgroundColor: colors.primarySoft,
                        foregroundColor: colors.primaryColor),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextField(
                            key: const ValueKey('inline-comment-input'),
                            controller: _input,
                            focusNode: _focus,
                            onTap: () {
                              if (_showEmoji) {
                                setState(() => _showEmoji = false);
                              }
                            },
                            minLines: 1,
                            maxLines: 4,
                            readOnly: widget.controller.isSubmitting,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            style: TextStyle(
                                fontSize: 14.5, color: colors.textPrimaryColor),
                            decoration: InputDecoration(
                                suffixIcon: IconButton(
                                    key: const ValueKey('inline-comment-emoji'),
                                    tooltip: _showEmoji
                                        ? 'Mở bàn phím bình luận'
                                        : 'Chọn emoji bình luận',
                                    onPressed: widget.controller.isSubmitting
                                        ? null
                                        : _toggleEmoji,
                                    icon: Icon(
                                        _showEmoji
                                            ? CirviaIcons.keyboard
                                            : CirviaIcons.emoji,
                                        size: 22,
                                        color: colors.primaryColor),
                                    constraints: const BoxConstraints(
                                        minWidth: 44, minHeight: 48),
                                    padding: const EdgeInsets.all(8)),
                                hintText: 'Viết bình luận...',
                                hintStyle:
                                    TextStyle(color: colors.textSecondaryColor),
                                filled: true,
                                fillColor: colors.elevatedSurfaceColor,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: BorderSide.none),
                                focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: BorderSide(
                                        color: colors.primaryColor,
                                        width: 1.5)),
                                enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: BorderSide.none)))),
                    ValueListenableBuilder(
                        valueListenable: _input,
                        builder: (context, value, _) => IconButton(
                            key: const ValueKey('inline-comment-send'),
                            tooltip: 'Gửi bình luận',
                            onPressed: widget.initialLoading ||
                                    widget.controller.isSubmitting ||
                                    value.text.trim().isEmpty
                                ? null
                                : _send,
                            color: colors.primaryColor,
                            icon: widget.controller.isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Icon(CirviaIcons.send, size: 21))),
                  ]),
              if (_showEmoji && MediaQuery.viewInsetsOf(context).bottom == 0)
                UnicodeEmojiPicker(textController: _input),
            ])));
  }
}
