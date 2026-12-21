import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart' show ApiException;
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../comments/presentation/controllers/comment_controller.dart';
import '../../../comments/presentation/widgets/inline_post_discussion.dart';
import '../../domain/models/post_model.dart';
import '../controllers/post_controller.dart';
import '../widgets/post_card_widget.dart';

class PostDetailScreen extends StatefulWidget {
  final PostModel post;
  final bool showComments;
  final AuthController authController;
  final PostController postController;
  final CommentController commentController;

  const PostDetailScreen({
    super.key,
    required this.post,
    this.showComments = false,
    required this.authController,
    required this.postController,
    required this.commentController,
  });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen>
    with WidgetsBindingObserver {
  late PostModel _currentPost;
  final _discussionKey = GlobalKey<InlinePostDiscussionState>();
  bool _commentsReady = false, _liking = false;
  bool _isLoadingPost = false;
  String? _postErrorMessage;
  bool _isDeletedOrNotFound = false;
  late final int? _viewerId;
  bool _visible = false, _appeared = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentPost = widget.post;
    _viewerId = widget.authController.currentUser?.id;
    widget.postController.addListener(_checkAccess);
    widget.postController.savedPosts?.addListener(_checkAccess);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchPostDetail();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.postController.removeListener(_checkAccess);
    widget.postController.savedPosts?.removeListener(_checkAccess);

    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible && !_visible && _appeared) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visible) _fetchPostDetail();
      });
    }
    _visible = visible;
    _appeared = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _visible) _fetchPostDetail();
  }

  void _checkAccess() {
    if (mounted &&
        (widget.postController.isPostUnavailable(_currentPost.id) ||
            widget.postController.savedPosts
                    ?.isBlocked(_currentPost.authorId) ==
                true)) {
      setState(() {
        _isDeletedOrNotFound = true;
        _isLoadingPost = false;
      });
    }
  }

  Future<void> _fetchPostDetail() async {
    if (!mounted || widget.authController.currentUser?.id != _viewerId) return;
    if (widget.postController.savedPosts?.isBlocked(_currentPost.authorId) ==
        true) {
      _checkAccess();
      return;
    }
    setState(() {
      _isLoadingPost = true;
      _postErrorMessage = null;
    });

    try {
      final latest = await widget.postController.getPostDetail(widget.post.id);
      if (!mounted || widget.authController.currentUser?.id != _viewerId) {
        return;
      }
      if (widget.postController.savedPosts?.isBlocked(_currentPost.authorId) ==
          true) {
        _checkAccess();
        return;
      }
      if (latest != null && mounted) {
        setState(() {
          _currentPost = latest;
          _isLoadingPost = false;
          _isDeletedOrNotFound = false;
        });
      } else if (mounted) {
        setState(() => _isLoadingPost = false);
      }
    } catch (e) {
      if (mounted) {
        final errorStr = e.toString();
        final is404 = (e is ApiException &&
                (e.statusCode == 404 || e.statusCode == 403)) ||
            errorStr.contains('404') ||
            errorStr.contains('NOT_FOUND') ||
            errorStr.contains('Không tìm thấy');
        setState(() {
          _isLoadingPost = false;
          _isDeletedOrNotFound = _isDeletedOrNotFound || is404;
          _postErrorMessage = is404
              ? 'Bài viết không tồn tại hoặc đã bị gỡ bỏ.'
              : 'Lỗi tải bài viết: $errorStr';
        });
      }
    }

    if (mounted && !_isDeletedOrNotFound) {
      await widget.commentController.loadComments(_currentPost.id);
      if (mounted) setState(() => _commentsReady = true);
    }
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
        title: const Text('Xác nhận xóa',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text(
            'Bạn có chắc chắn muốn xóa bài viết này không? Hành động này không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Hủy',
                style: TextStyle(
                    color: CommunityTheme.of(context).textSecondaryColor)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444)),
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
              content: Text(
                  'Xóa bài viết thất bại: ${widget.postController.errorMessage ?? "Lỗi không xác định"}'),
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

  Future<void> _handleToggleLike() async {
    if (_liking) return;
    _liking = true;
    final before = _currentPost;
    final originalLiked = _currentPost.isLiked;
    final originalCount = _currentPost.likeCount;
    final newLiked = !originalLiked;
    final newCount = newLiked
        ? originalCount + 1
        : (originalCount > 0 ? originalCount - 1 : 0);

    setState(() {
      _currentPost =
          _currentPost.copyWith(isLiked: newLiked, likeCount: newCount);
    });

    final success = await widget.postController.toggleLike(before);
    if (!success && mounted) {
      setState(() {
        _currentPost = _currentPost.copyWith(
            isLiked: originalLiked, likeCount: originalCount);
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.postController.errorMessage ??
              'Không thể cập nhật lượt thích. Vui lòng thử lại.')));
    }
    if (mounted) setState(() => _liking = false);
  }

  Future<void> _refreshCounts() async {
    try {
      final fresh = await widget.postController.getPostDetail(_currentPost.id);
      if (mounted && fresh != null) setState(() => _currentPost = fresh);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Đã cập nhật bình luận. Chưa thể cập nhật số lượng, hãy kéo để tải lại.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            if (widget.authController.currentUser?.id != _viewerId) {
              return Scaffold(
                  appBar: AppBar(title: const Text('Bài viết')),
                  body: const CommunityListState(
                      message:
                          'Phiên đăng nhập đã thay đổi. Vui lòng mở lại bài viết.'));
            }
            final name = _isDeletedOrNotFound
                ? ''
                : _currentPost.authorDisplayName.trim();
            return Scaffold(
              appBar: AppBar(
                  centerTitle: true,
                  leadingWidth: 56,
                  titleSpacing: 0,
                  leading: const BackButton(),
                  actions: const [SizedBox(width: 56)],
                  title: Text(name.isEmpty ? 'Bài viết' : 'Bài viết của $name',
                      key: const ValueKey('post-detail-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CommunityTheme.of(context).textPrimaryColor)),
                  bottom: _isLoadingPost
                      ? const PreferredSize(
                          preferredSize: Size.fromHeight(2),
                          child: LinearProgressIndicator(minHeight: 2))
                      : null),
              body: _isDeletedOrNotFound
                  ? const CommunityListState(
                      message:
                          'Bài viết không tồn tại hoặc bạn không có quyền truy cập.',
                      icon: Icons.article_outlined)
                  : InlinePostDiscussion(
                      key: _discussionKey,
                      postId: _currentPost.id,
                      commentCount: _currentPost.commentCount,
                      authController: widget.authController,
                      controller: widget.commentController,
                      initialLoading: !_commentsReady,
                      showComments: widget.showComments,
                      onRefresh: _fetchPostDetail,
                      onCommentsChanged: _refreshCounts,
                      postContent: Column(children: [
                        if (_postErrorMessage != null)
                          CommunityListState(
                              message: _postErrorMessage!,
                              icon: Icons.wifi_off_outlined,
                              onRetry: _fetchPostDetail),
                        PostCardWidget(
                            post: _currentPost,
                            authController: widget.authController,
                            bookmarkController:
                                widget.postController.savedPosts,
                            currentUserId:
                                widget.authController.currentUser?.id,
                            onPostTap: null,
                            onLikeTap: _handleToggleLike,
                            onCommentTap: () =>
                                _discussionKey.currentState?.scrollToComments(),
                            onEditTap: _navigateToEditPost,
                            onDeleteTap: _confirmDeletePost),
                      ])),
            );
          }));
}
