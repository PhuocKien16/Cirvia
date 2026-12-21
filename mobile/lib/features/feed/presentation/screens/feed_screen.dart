import 'package:flutter/material.dart';
import '../../../notices/presentation/controllers/friend_notification_controller.dart';
import '../../../notices/presentation/widgets/notification_bell.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/cirvia_skeleton.dart';
import '../../../../shared/widgets/cirvia_wordmark.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import '../../../stories/presentation/controllers/stories_controller.dart';
import '../../../stories/presentation/widgets/story_rail.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';

class FeedScreen extends StatefulWidget {
  final AuthController authController;
  final PostController postController;
  final FriendNotificationController notificationController;
  final StoriesController? stories;

  const FeedScreen({
    super.key,
    required this.authController,
    required this.postController,
    required this.notificationController,
    this.stories,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  int _currentNavIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.postController.loadFeed(refresh: true);
      widget.stories?.load();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.authController.isAuthenticated &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      widget.postController.loadFeed(refresh: true);
      widget.stories?.load();
    }
  }

  void _onNavTap(int index) {
    if (index == 4) {
      Navigator.of(context)
          .pushNamed('/profile', arguments: 'feed-tab')
          .then((_) {
        if (mounted && widget.authController.isAuthenticated) {
          widget.postController.loadFeed(refresh: true);
        }
      });
    } else if (index == 1) {
      Navigator.of(context).pushNamed('/search');
    } else if (index == 3) {
      Navigator.of(context).pushNamed('/chat');
    } else {
      setState(() => _currentNavIndex = index);
    }
  }

  void _navigateToCreatePost() {
    Navigator.of(context).pushNamed('/create-post').then((_) {
      // Refresh feed when returning from Create Post
      widget.postController.loadFeed(refresh: true);
    });
  }

  Future<void> _handleLike(PostModel post) async {
    final success = await widget.postController.toggleLike(post);
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.postController.errorMessage ??
              'Không thể cập nhật lượt thích. Vui lòng thử lại.')));
    }
  }

  void _navigateToEditPost(PostModel post) {
    Navigator.of(context).pushNamed('/edit-post', arguments: post).then((res) {
      if (res != null) {
        widget.postController.loadFeed(refresh: true);
      }
    });
  }

  Future<void> _confirmDeletePost(PostModel post) async {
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
      final success = await widget.postController.deletePost(post.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bài viết thành công')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Xóa bài viết thất bại: ${widget.postController.errorMessage ?? "Lỗi không xác định"}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.authController,
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final user = widget.authController.currentUser;

    return Theme(
        data: CommunityTheme.scoped(Theme.of(context)),
        child: Scaffold(
          backgroundColor: CommunityTheme.of(context).backgroundColor,
          appBar: AppBar(
            centerTitle: false,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            backgroundColor: CommunityTheme.of(context).surfaceColor,
            elevation: 0,
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            title: const CirviaWordmark(),
            actions: [
              Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: NotificationBell(
                      controller: widget.notificationController,
                      foregroundColor:
                          CommunityTheme.of(context).textPrimaryColor)),
            ],
          ),
          bottomNavigationBar: BottomNavBar(
            currentIndex: _currentNavIndex,
            onTap: _onNavTap,
            onCreateTap: _navigateToCreatePost,
          ),
          body: RefreshIndicator(
            color: CommunityTheme.of(context).primaryColor,
            onRefresh: () async {
              await Future.wait([
                widget.postController.loadFeed(refresh: true),
                widget.notificationController.loadCount(),
                if (widget.stories != null) widget.stories!.load(),
              ]);
            },
            child: ListenableBuilder(
              listenable: widget.postController,
              builder: (context, _) {
                final posts = widget.postController.posts;
                final isLoading = widget.postController.isLoading;
                final errorMessage = widget.postController.errorMessage;

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    if (widget.stories != null)
                      StoryRail(
                          controller: widget.stories!,
                          ownName: user?.displayName ?? '',
                          ownAvatar: user?.avatarId),

                    // 2. Quick Create Post Banner
                    _buildQuickCreateBanner(user?.displayName),

                    // 3. Error Banner (if any)
                    if (errorMessage != null && posts.isEmpty)
                      Container(
                        margin: const EdgeInsets.all(16),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color:
                              CommunityTheme.of(context).errorBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color:
                                  CommunityTheme.of(context).errorBorderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline,
                                color: CommunityTheme.of(context)
                                    .destructiveColor),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Lỗi kết nối: $errorMessage',
                                style: TextStyle(
                                    color: CommunityTheme.of(context)
                                        .destructiveColor,
                                    fontSize: 13),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  widget.postController.loadFeed(refresh: true),
                              child: Text('Thử lại',
                                  style: TextStyle(
                                      color: CommunityTheme.of(context)
                                          .primaryColor)),
                            ),
                          ],
                        ),
                      ),

                    // 4. Loading indicator or Posts List or Empty State
                    if (isLoading && posts.isEmpty)
                      _buildLoadingSkeleton()
                    else if (posts.isEmpty && errorMessage == null)
                      _buildEmptyState()
                    else
                      ...posts.map(
                        (post) => PostCardWidget(
                          bookmarkController: widget.postController.savedPosts,
                          post: post,
                          authController: widget.authController,
                          currentUserId: user?.id,
                          onEditTap: () => _navigateToEditPost(post),
                          onDeleteTap: () => _confirmDeletePost(post),
                          onLikeTap: () => _handleLike(post),
                          onCommentTap: () {
                            Navigator.of(context).pushNamed(
                              '/post-detail',
                              arguments: (post: post, showComments: true),
                            );
                          },
                          onPostTap: () {
                            Navigator.of(context)
                                .pushNamed(
                              '/post-detail',
                              arguments: post,
                            )
                                .then((_) {
                              widget.postController.loadFeed(refresh: true);
                            });
                          },
                        ),
                      ),

                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ),
        ));
  }

  Widget _buildQuickCreateBanner(String? userName) {
    final colors = CommunityTheme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceColor,
        border: Border(
          bottom: BorderSide(color: colors.borderSoftColor, width: 0.8),
        ),
      ),
      child: Row(
        children: [
          ProfileAvatar(
              backgroundColor: colors.primarySoft,
              foregroundColor: colors.primaryColor,
              displayName: widget.authController.currentUser?.displayName ?? '',
              avatarId: widget.authController.currentUser?.avatarId,
              radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              key: const ValueKey('feed-composer'),
              onTap: _navigateToCreatePost,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  color: colors.elevatedSurfaceColor,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  'Bạn đang nghĩ gì?',
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.textSecondaryColor,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: colors.primaryTint,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              tooltip: 'Thêm ảnh vào bài viết',
              icon:
                  Icon(CirviaIcons.image, color: colors.primaryColor, size: 20),
              onPressed: _navigateToCreatePost,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.all(32),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: CommunityTheme.of(context).surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CommunityTheme.of(context).borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: CommunityTheme.of(context).primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.feed_outlined,
                size: 32, color: CommunityTheme.of(context).primaryColor),
          ),
          const SizedBox(height: 16),
          Text(
            'Chưa có bài viết nào.',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: CommunityTheme.of(context).textPrimaryColor),
          ),
          const SizedBox(height: 6),
          Text(
            'Hãy là người đầu tiên chia sẻ khoảnh khắc với cộng đồng Cirvia!',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13,
                color: CommunityTheme.of(context).textSecondaryColor,
                height: 1.4),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _navigateToCreatePost,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Tạo bài viết ngay'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return const Column(
      children: [
        CirviaPostSkeleton(),
        SizedBox(height: 8),
        CirviaPostSkeleton(),
        SizedBox(height: 8),
        CirviaPostSkeleton(),
      ],
    );
  }
}
