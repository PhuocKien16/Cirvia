import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';

class FeedScreen extends StatefulWidget {
  final AuthController authController;
  final PostController postController;

  const FeedScreen({
    super.key,
    required this.authController,
    required this.postController,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  int _currentNavIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.postController.loadFeed(refresh: true);
    });
  }

  void _onNavTap(int index) {
    if (index == 4) {
      Navigator.of(context).pushNamed('/profile');
    } else if (index == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tính năng Khám phá đang được phát triển')),
      );
    } else if (index == 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tính năng Tin nhắn đang được phát triển')),
      );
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
      final success = await widget.postController.deletePost(post.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bài viết thành công')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Xóa bài viết thất bại: ${widget.postController.errorMessage ?? "Lỗi không xác định"}'),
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
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primaryColor, width: 2.5),
              ),
              child: const Center(
                child: Text(
                  'C',
                  style: TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Cirvia',
              style: TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          // Notification Bell with red badge dot
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_outlined, color: AppTheme.textPrimaryColor, size: 24),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tính năng Thông báo đang được phát triển')),
                  );
                },
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline, color: AppTheme.textPrimaryColor, size: 22),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tính năng Tin nhắn đang được phát triển')),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16, left: 4),
            child: GestureDetector(
              onTap: () => Navigator.of(context).pushNamed('/profile'),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: AppTheme.mintBackground,
                child: Text(
                  (user?.displayName.isNotEmpty ?? false)
                      ? user!.displayName[0].toUpperCase()
                      : 'U',
                  style: const TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentNavIndex,
        onTap: _onNavTap,
        onCreateTap: _navigateToCreatePost,
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () => widget.postController.loadFeed(refresh: true),
        child: ListenableBuilder(
          listenable: widget.postController,
          builder: (context, _) {
            final posts = widget.postController.posts;
            final isLoading = widget.postController.isLoading;
            final errorMessage = widget.postController.errorMessage;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                // 1. Community Authors Bar (Real active users from feed)
                _buildStoriesBar(user?.displayName, posts),

                // 2. Quick Create Post Banner
                _buildQuickCreateBanner(user?.displayName),

                // 3. Error Banner (if any)
                if (errorMessage != null && posts.isEmpty)
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF87171)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Color(0xFFB91C1C)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Lỗi kết nối: $errorMessage',
                            style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
                          ),
                        ),
                        TextButton(
                          onPressed: () => widget.postController.loadFeed(refresh: true),
                          child: const Text('Thử lại', style: TextStyle(color: AppTheme.primaryColor)),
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
                      post: post,
                      currentUserId: user?.id,
                      onEditTap: () => _navigateToEditPost(post),
                      onDeleteTap: () => _confirmDeletePost(post),
                      onLikeTap: () => widget.postController.toggleLike(post),
                      onCommentTap: () {
                        Navigator.of(context).pushNamed(
                          '/comments',
                          arguments: post,
                        );
                      },
                      onPostTap: () {
                        Navigator.of(context).pushNamed(
                          '/post-detail',
                          arguments: post,
                        ).then((_) {
                          widget.postController.loadFeed(refresh: true);
                        });
                      },
                    ),
                  ),

                const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStoriesBar(String? userName, List<dynamic> posts) {
    final seen = <int>{};
    final distinctAuthors = [];
    for (final p in posts) {
      if (!seen.contains(p.authorId)) {
        seen.add(p.authorId);
        distinctAuthors.add(p);
      }
    }

    return Container(
      height: 94,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          // Current User Action
          GestureDetector(
            onTap: _navigateToCreatePost,
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Column(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 27,
                        backgroundColor: AppTheme.mintBackground,
                        child: Text(
                          (userName?.isNotEmpty ?? false) ? userName![0].toUpperCase() : 'U',
                          style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: AppTheme.primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.add, size: 14, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tạo bài viết',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimaryColor),
                  ),
                ],
              ),
            ),
          ),
          ...distinctAuthors.map(
            (authorPost) => Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.primaryColor, width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 24.5,
                      backgroundColor: const Color(0xFFE2E8F0),
                      child: Text(
                        authorPost.authorDisplayName.isNotEmpty ? authorPost.authorDisplayName[0].toUpperCase() : 'U',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textSecondaryColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 58,
                    child: Text(
                      authorPost.authorDisplayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCreateBanner(String? userName) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppTheme.mintBackground,
            child: Text(
              (userName?.isNotEmpty ?? false) ? userName![0].toUpperCase() : 'U',
              style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: _navigateToCreatePost,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
                ),
                child: const Text(
                  'Bạn đang nghĩ gì?',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.image_outlined, color: AppTheme.primaryColor, size: 24),
            onPressed: _navigateToCreatePost,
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
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppTheme.mintBackground,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.feed_outlined, size: 32, color: AppTheme.primaryColor),
          ),
          const SizedBox(height: 16),
          const Text(
            'Chưa có bài viết nào.',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
          ),
          const SizedBox(height: 6),
          const Text(
            'Hãy là người đầu tiên chia sẻ khoảnh khắc với cộng đồng Cirvia!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor, height: 1.4),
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
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: List.generate(
          3,
          (index) => Container(
            margin: const EdgeInsets.only(bottom: 16),
            height: 180,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
            ),
          ),
        ),
      ),
    );
  }
}
