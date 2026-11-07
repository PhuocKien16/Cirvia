import 'package:flutter/material.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../posts/domain/models/post_model.dart';
import '../../../posts/presentation/controllers/post_controller.dart';
import '../../../posts/presentation/widgets/post_card_widget.dart';
import '../controllers/profile_controller.dart';

class ProfileScreen extends StatefulWidget {
  final AuthController authController;
  final ProfileController profileController;
  final PostController postController;

  const ProfileScreen({
    super.key,
    required this.authController,
    required this.profileController,
    required this.postController,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  int _selectedTabIndex = 0;
  int _currentNavIndex = 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.profileController.loadProfilePosts();
    });
  }

  void _onNavTap(int index) {
    if (index == 0) {
      Navigator.of(context).pushReplacementNamed('/feed');
    } else if (index == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tính năng Khám phá đang được phát triển')),
      );
    } else if (index == 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tính năng Tin nhắn đang được phát triển')),
      );
    } else if (index == 4) {
      // Already on profile
      widget.profileController.loadProfilePosts();
    }
  }

  void _navigateToCreatePost() {
    Navigator.of(context).pushNamed('/create-post').then((_) {
      widget.profileController.loadProfilePosts();
    });
  }

  void _navigateToEditPost(PostModel post) {
    Navigator.of(context).pushNamed('/edit-post', arguments: post).then((res) {
      if (res != null) {
        widget.profileController.loadProfilePosts();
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
      final success = await widget.profileController.deletePost(post.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bài viết thành công')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Xóa bài viết thất bại: ${widget.profileController.errorMessage ?? "Lỗi không xác định"}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Bạn có chắc chắn muốn đăng xuất khỏi tài khoản Cirvia?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await widget.authController.logout();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }

  String _resolveImageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = AppConfig.apiBaseUrl.replaceAll('/api/v1', '');
    return '$base$path';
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
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppTheme.textPrimaryColor),
            onSelected: (value) {
              if (value == 'logout') {
                _handleLogout();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Color(0xFFEF4444), size: 20),
                    SizedBox(width: 10),
                    Text('Đăng xuất', style: TextStyle(color: Color(0xFFEF4444))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentNavIndex,
        onTap: _onNavTap,
        onCreateTap: _navigateToCreatePost,
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: () => widget.profileController.loadProfilePosts(),
        child: ListenableBuilder(
          listenable: widget.profileController,
          builder: (context, _) {
            final myPosts = widget.profileController.myPosts;
            final totalPostCount = widget.profileController.totalPostCount;
            final isLoading = widget.profileController.isLoading;
            final errorMessage = widget.profileController.errorMessage;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                // 1. Cover & Header Card
                _buildProfileHeaderCard(user, totalPostCount),

                const SizedBox(height: 12),

                // 2. Stats Row Card (Accurate total post count from MySQL totalElements)
                _buildStatsCard(myPosts, totalPostCount),

                const SizedBox(height: 12),

                // 3. Tab Bar (Bài viết, Ảnh, Đã thích)
                _buildTabsBar(totalPostCount),

                const SizedBox(height: 8),

                // 4. Tab Content
                if (_selectedTabIndex == 0) ...[
                  if (isLoading && myPosts.isEmpty)
                    _buildLoadingIndicator()
                  else if (errorMessage != null && myPosts.isEmpty)
                    _buildErrorCard(errorMessage)
                  else if (myPosts.isEmpty)
                    _buildEmptyPostsState()
                  else
                    ...myPosts.map(
                      (post) => PostCardWidget(
                        post: post,
                        currentUserId: user?.id,
                        onEditTap: () => _navigateToEditPost(post),
                        onDeleteTap: () => _confirmDeletePost(post),
                        onLikeTap: () => widget.profileController.toggleLike(post),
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
                            widget.profileController.loadProfilePosts();
                          });
                        },
                      ),
                    ),
                ] else if (_selectedTabIndex == 1) ...[
                  _buildPhotosTab(myPosts),
                ] else ...[
                  _buildLikedTab(),
                ],

                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildProfileHeaderCard(dynamic user, int postCount) {
    final displayName = (user?.displayName != null && user!.displayName.isNotEmpty)
        ? user.displayName
        : 'Người dùng Cirvia';
    final emailHandle = (user?.email != null && user!.email.isNotEmpty)
        ? '@${user!.email.split('@')[0]}'
        : '@cirvia_user';
    final bio = (user?.bio != null && user!.bio!.isNotEmpty)
        ? user.bio!
        : 'Chưa cập nhật tiểu sử giới thiệu.';
    final badgeLabel = (user?.role != null && user!.role.toString().contains('admin'))
        ? 'Quản trị viên'
        : (postCount >= 5 ? 'Thành viên năng nổ' : 'Thành viên Cirvia');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Gradient Cover Banner
          Container(
            height: 90,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(19),
                topRight: Radius.circular(19),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFCCF7ED),
                  Color(0xFFE5FFF4),
                  Color(0xFFD4F8F0),
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 10,
                  right: 12,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.85),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.camera_alt_outlined, size: 20, color: AppTheme.textSecondaryColor),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Tính năng thay đổi ảnh bìa đang được phát triển')),
                        );
                      },
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Avatar & Action Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Avatar with Verified badge
                Transform.translate(
                  offset: const Offset(0, -32),
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 38,
                          backgroundColor: AppTheme.mintBackground,
                          child: Text(
                            displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_circle,
                            color: AppTheme.primaryColor,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Edit Profile Button
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton.icon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Tính năng chỉnh sửa thông tin sẽ được mở trong phiên bản tiếp theo')),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined, size: 15, color: AppTheme.textPrimaryColor),
                    label: const Text(
                      'Chỉnh sửa hồ sơ',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // User Info & Bio
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name + Dynamic Tag
                Row(
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.mintBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFB2EFE2), width: 0.8),
                      ),
                      child: Text(
                        badgeLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  emailHandle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  bio,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF334155),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                // Metadata Row (Role status, Join Date)
                Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 14, color: AppTheme.textSecondaryColor),
                    const SizedBox(width: 4),
                    const Text(
                      'Tài khoản đã xác thực',
                      style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                    ),
                    const SizedBox(width: 14),
                    const Icon(Icons.calendar_today_outlined, size: 14, color: AppTheme.textSecondaryColor),
                    const SizedBox(width: 4),
                    Text(
                      'Đã tham gia ${user?.createdAt != null ? DateFormatter.formatJoinedDate(user!.createdAt) : 'gần đây'}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(List<PostModel> myPosts, int totalPostCount) {
    final totalLikes = myPosts.fold<int>(0, (sum, p) => sum + p.likeCount);
    final totalComments = myPosts.fold<int>(0, (sum, p) => sum + p.commentCount);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildStatColumn('$totalPostCount', 'Bài viết'),
          Container(height: 24, width: 1, color: AppTheme.borderColor),
          _buildStatColumn('$totalLikes', 'Lượt thích'),
          Container(height: 24, width: 1, color: AppTheme.borderColor),
          _buildStatColumn('$totalComments', 'Bình luận'),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTabsBar(int postCount) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          _buildTabItem(0, Icons.article_outlined, 'Bài viết ($postCount)'),
          _buildTabItem(1, Icons.image_outlined, 'Ảnh'),
          _buildTabItem(2, Icons.favorite_border, 'Đã thích'),
        ],
      ),
    );
  }

  Widget _buildTabItem(int index, IconData icon, String label) {
    final isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTabIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotosTab(List<PostModel> posts) {
    final photos = posts.where((p) => p.imageUrl != null && p.imageUrl!.isNotEmpty).map((p) => p.imageUrl!).toList();

    if (photos.isEmpty) {
      return Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: const Column(
          children: [
            Icon(Icons.photo_library_outlined, size: 40, color: AppTheme.textSecondaryColor),
            SizedBox(height: 12),
            Text(
              'Chưa có ảnh nào.',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
            ),
            SizedBox(height: 4),
            Text(
              'Hình ảnh bạn đăng trong các bài viết sẽ hiển thị ở đây.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: photos.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemBuilder: (context, index) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              _resolveImageUrl(photos[index]),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: const Color(0xFFE2E8F0),
                child: const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLikedTab() {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: const Column(
        children: [
          Icon(Icons.favorite_outline, size: 40, color: AppTheme.textSecondaryColor),
          SizedBox(height: 12),
          Text(
            'Chưa hỗ trợ danh sách bài viết đã thích',
            style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
          ),
          SizedBox(height: 6),
          Text(
            'Máy chủ hiện tại chưa cung cấp API truy vấn bài viết đã thích. Mục này sẽ hiển thị khi backend hỗ trợ.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPostsState() {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppTheme.mintBackground,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.article_outlined, size: 28, color: AppTheme.primaryColor),
          ),
          const SizedBox(height: 14),
          const Text(
            'Chưa có bài viết nào.',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
          ),
          const SizedBox(height: 4),
          const Text(
            'Chia sẻ suy nghĩ hoặc hình ảnh đầu tiên của bạn!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _navigateToCreatePost,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Tạo bài viết'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor, strokeWidth: 2),
      ),
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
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
              'Lỗi kết nối: $error',
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: () => widget.profileController.loadProfilePosts(),
            child: const Text('Thử lại', style: TextStyle(color: AppTheme.primaryColor)),
          ),
        ],
      ),
    );
  }
}
