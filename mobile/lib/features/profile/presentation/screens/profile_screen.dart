import 'package:flutter/material.dart';
import '../../../chat/presentation/controllers/chat_inbox_controller.dart';
import '../../../chat/presentation/widgets/start_chat_button.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/cirvia_wordmark.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import '../../../../shared/widgets/main_navigation_scope.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../posts/domain/models/post_model.dart';
import '../../../posts/presentation/controllers/post_controller.dart';
import '../../../posts/presentation/widgets/post_card_widget.dart';
import '../../../posts/presentation/widgets/saved_posts_panel.dart';
import '../controllers/profile_controller.dart';
import '../../../friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../../friend_requests/presentation/widgets/relationship_actions.dart';
import '../../../friends/presentation/controllers/friends_controller.dart';
import '../widgets/profile_friends_statistic.dart';
import '../widgets/profile_statistic_tile.dart';
import '../widgets/profile_action_buttons.dart';
import '../../../friends/presentation/widgets/unfriend_menu.dart';
import '../../../notices/presentation/controllers/friend_notification_controller.dart';
import '../../../notices/presentation/widgets/notification_bell.dart';
import '../../../blocking/presentation/controllers/blocking_controller.dart';
import '../../../blocking/presentation/widgets/block_user_action.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';

class ProfileScreen extends StatefulWidget {
  final bool openedFromFeed;
  final AuthController authController;
  final ProfileController profileController;
  final PostController postController;
  final FriendRequestController friendRequestController;
  final FriendsController friendsController;
  final FriendNotificationController notificationController;
  final BlockingController blockingController;
  final ChatInboxController? chatController;

  const ProfileScreen({
    super.key,
    this.openedFromFeed = false,
    this.chatController,
    required this.authController,
    required this.profileController,
    required this.postController,
    required this.friendRequestController,
    required this.friendsController,
    required this.notificationController,
    required this.blockingController,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  final int _currentNavIndex = 4;
  bool get _isPublic => widget.profileController.publicUserId != null;
  String? _identityError;
  bool _showSaved = false;
  late final ScrollController _scrollController;
  int? _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = widget.authController.currentUser?.id;
    if (!_isPublic) _showSaved = widget.profileController.showSaved;
    _scrollController = ScrollController(
        initialScrollOffset:
            _isPublic ? 0 : widget.profileController.scrollOffset);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh(refreshIdentity: false);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.authController.isAuthenticated &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      _refresh();
    }
  }

  void _onNavTap(int index) {
    if (_isPublic) {
      final navigation = MainNavigationScope.maybeOf(context);
      if (navigation != null) {
        navigation.openTab(index);
      } else {
        // Embedded/test hosts still reuse the same bar and named routes.
        final route =
            {0: '/feed', 1: '/search', 3: '/chat', 4: '/profile'}[index];
        if (route != null) Navigator.of(context).pushReplacementNamed(route);
      }
      return;
    }
    if (index == 0) {
      if (widget.openedFromFeed) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacementNamed('/feed');
      }
    } else if (index == 1) {
      Navigator.of(context).pushNamed('/search');
    } else if (index == 3) {
      Navigator.of(context).pushNamed('/chat');
    } else if (index == 4) {
      // Already on profile
      _refresh();
    }
  }

  void _navigateToCreatePost() {
    Navigator.of(context).pushNamed('/create-post').then((_) {
      _refresh();
    });
  }

  void _navigateToEditPost(PostModel post) {
    Navigator.of(context).pushNamed('/edit-post', arguments: post).then((res) {
      if (res != null) {
        _refresh();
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
      final success = await widget.profileController.deletePost(post.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa bài viết thành công')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Xóa bài viết thất bại: ${widget.profileController.errorMessage ?? "Lỗi không xác định"}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).pushNamed('/settings');
    if (mounted && widget.authController.isAuthenticated) await _refresh();
  }

  Future<void> _refresh({bool refreshIdentity = true}) async {
    final userId = widget.authController.currentUser?.id;
    if (_isPublic && widget.profileController.publicUserId != userId) {
      widget.profileController.clear();
      await widget.friendRequestController
          .loadRelationship(widget.profileController.publicUserId!);
      if (!mounted) return;
    }
    await Future.wait([
      widget.profileController
          .loadProfilePosts(refresh: true, currentUserId: userId),
      if (!_isPublic &&
          (refreshIdentity ||
              widget.authController.lastVerifiedAt == null ||
              DateTime.now()
                      .difference(widget.authController.lastVerifiedAt!) >=
                  const Duration(seconds: 30)))
        _refreshIdentity(),
      if (!_isPublic) widget.friendsController.loadCount(),
      if (!_isPublic && _showSaved) widget.postController.savedPosts!.refresh(),
    ]);
  }

  Future<void> _refreshIdentity() async {
    try {
      await widget.authController.refreshCurrentUser();
      if (mounted) setState(() => _identityError = null);
    } catch (e) {
      if (mounted) setState(() => _identityError = e.toString());
    }
  }

  @override
  void dispose() {
    if (!_isPublic &&
        _ownerId != null &&
        widget.authController.currentUser?.id == _ownerId &&
        _scrollController.hasClients) {
      widget.profileController.scrollOffset = _scrollController.offset;
    }
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (_isPublic) widget.profileController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([
          widget.authController,
          widget.profileController,
          widget.friendRequestController
        ]),
        builder: (context, _) => Theme(
          data: CommunityTheme.scoped(Theme.of(context)),
          child: Builder(builder: _build),
        ),
      );

  Widget _build(BuildContext context) {
    final target = widget.profileController.publicUserId;
    final relationship = target == null
        ? null
        : widget.friendRequestController.relationshipFor(target);
    if (_isPublic &&
        (widget.profileController.accessRestricted ||
            relationship?.state == RelationshipState.unavailable)) {
      return Scaffold(
          bottomNavigationBar: _bottomNavigation(),
          appBar: AppBar(
              backgroundColor: CommunityTheme.of(context).surfaceColor,
              foregroundColor: CommunityTheme.of(context).textPrimaryColor,
              surfaceTintColor: Colors.transparent,
              title: Text('Hồ sơ',
                  style: TextStyle(
                      color: CommunityTheme.of(context).textPrimaryColor)),
              actions: [
                BlockUserAction(
                    controller: widget.blockingController,
                    userId: target!,
                    displayName: 'tài khoản này',
                    onChanged: _refresh),
              ]),
          body: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Icon(Icons.person_off_outlined, size: 56),
                    const SizedBox(height: 16),
                    const Text('Không thể xem hồ sơ này.',
                        textAlign: TextAlign.center),
                    if (relationship?.blockedByMe == true)
                      FilledButton(
                          onPressed: widget.blockingController.isBusy(target)
                              ? null
                              : () async {
                                  if (await confirmBlockChange(
                                          context,
                                          widget.blockingController,
                                          target,
                                          'tài khoản này',
                                          block: false) &&
                                      mounted) {
                                    _refresh();
                                  }
                                },
                          child: const Text('Bỏ chặn')),
                    TextButton(
                        onPressed: _refresh, child: const Text('Làm mới')),
                  ])));
    }
    final dynamic user = _isPublic
        ? widget.profileController.publicProfile
        : widget.authController.currentUser;

    return Scaffold(
      backgroundColor: CommunityTheme.of(context).backgroundColor,
      appBar: AppBar(
        backgroundColor: CommunityTheme.of(context).surfaceColor,
        elevation: 0,
        automaticallyImplyLeading: _isPublic,
        titleSpacing: 16,
        centerTitle: false,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: CommunityTheme.of(context).textPrimaryColor,
        title: _isPublic
            ? Text('Hồ sơ',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: CommunityTheme.of(context).textPrimaryColor))
            : const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: CirviaWordmark()),
        actions: [
          NotificationBell(
              controller: widget.notificationController,
              foregroundColor: CommunityTheme.of(context).textPrimaryColor),
          if (_isPublic && target != widget.authController.currentUser?.id)
            BlockUserAction(
                controller: widget.blockingController,
                userId: target!,
                displayName:
                    widget.profileController.publicProfile?.displayName ??
                        'tài khoản này',
                onChanged: _refresh),
          if (!_isPublic)
            Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Material(
                    color: CommunityTheme.of(context).elevatedSurfaceColor,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      tooltip: 'Cài đặt & quyền riêng tư',
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      padding: EdgeInsets.zero,
                      icon: Icon(CirviaIcons.settings,
                          size: 21,
                          color: CommunityTheme.of(context).textPrimaryColor),
                      onPressed: _openSettings,
                    ))),
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: _bottomNavigation(),
      body: RefreshIndicator(
        color: CommunityTheme.of(context).primaryColor,
        onRefresh: _refresh,
        child: ListenableBuilder(
          listenable: widget.profileController,
          builder: (context, _) {
            final myPosts = widget.profileController.myPosts;
            final totalPostCount = widget.profileController.totalPostCount;
            final isLoading = widget.profileController.isLoading;
            final errorMessage = widget.profileController.errorMessage;

            return ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (_identityError != null) _buildErrorCard(_identityError!),
                Container(
                  decoration: BoxDecoration(
                    color: CommunityTheme.of(context).surfaceColor,
                    border: Border(
                      bottom: BorderSide(
                          color: CommunityTheme.of(context).borderSoftColor,
                          width: 0.8),
                    ),
                  ),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProfileHeader(user),
                      _buildStatsCard(totalPostCount),
                      const SizedBox(height: 12),
                      _buildProfileActions(),
                      if (!_isPublic &&
                          widget.postController.savedPosts != null)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                            child: SegmentedButton<bool>(
                                style: ButtonStyle(
                                  backgroundColor:
                                      WidgetStateProperty.resolveWith(
                                          (states) => states.contains(
                                                  WidgetState.selected)
                                              ? CommunityTheme.of(context)
                                                  .primarySoft
                                              : CommunityTheme.of(context)
                                                  .elevatedSurfaceColor),
                                  foregroundColor:
                                      WidgetStateProperty.resolveWith(
                                          (states) => states.contains(
                                                  WidgetState.selected)
                                              ? CommunityTheme.of(context)
                                                  .primaryDarkColor
                                              : CommunityTheme.of(context)
                                                  .textSecondaryColor),
                                  side: const WidgetStatePropertyAll(
                                      BorderSide.none),
                                  shape: WidgetStatePropertyAll(
                                      RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12))),
                                ),
                                segments: const [
                                  ButtonSegment(
                                      value: false,
                                      label: Text('Bài viết'),
                                      icon: Icon(CirviaIcons.posts, size: 18)),
                                  ButtonSegment(
                                      value: true,
                                      label: Text('Đã lưu'),
                                      icon:
                                          Icon(CirviaIcons.bookmark, size: 18)),
                                ],
                                selected: {_showSaved},
                                onSelectionChanged: (selection) {
                                  if (widget.authController.currentUser?.id !=
                                      _ownerId) {
                                    return;
                                  }
                                  setState(() => _showSaved = selection.single);
                                  widget.profileController.showSaved =
                                      _showSaved;
                                  if (_showSaved) {
                                    widget.postController.savedPosts!.refresh();
                                  }
                                })),
                    ],
                  ),
                ),
                Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                        _isPublic
                            ? 'Bài viết'
                            : _showSaved
                                ? 'Đã lưu'
                                : 'Bài viết của tôi',
                        key: const ValueKey('profile-posts-heading'),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color:
                                CommunityTheme.of(context).textPrimaryColor))),
                if (!_isPublic && _showSaved)
                  SavedPostsPanel(
                      controller: widget.postController.savedPosts!,
                      itemBuilder: _savedPostCard)
                else if (isLoading && myPosts.isEmpty)
                  _buildLoadingIndicator()
                else if (errorMessage != null && myPosts.isEmpty)
                  _buildErrorCard(errorMessage)
                else if (myPosts.isEmpty)
                  _buildEmptyPostsState()
                else
                  ...myPosts.map(
                    (post) => PostCardWidget(
                      bookmarkController: widget.postController.savedPosts,
                      post: post,
                      currentUserId: widget.authController.currentUser?.id,
                      authController: widget.authController,
                      onEditTap: post.isHidden
                          ? null
                          : () => _navigateToEditPost(post),
                      onDeleteTap:
                          post.isHidden ? null : () => _confirmDeletePost(post),
                      onLikeTap: () =>
                          widget.profileController.toggleLike(post),
                      onCommentTap: () async {
                        if (post.isHidden) return;
                        await Navigator.of(context).pushNamed(
                          '/post-detail',
                          arguments: (post: post, showComments: true),
                        );
                        if (mounted) await _refresh();
                      },
                      onPostTap: () {
                        if (post.isHidden) return;
                        Navigator.of(context)
                            .pushNamed(
                          '/post-detail',
                          arguments: post,
                        )
                            .then((_) {
                          _refresh();
                        });
                      },
                    ),
                  ),
                if (!_showSaved && errorMessage != null && myPosts.isNotEmpty)
                  _buildErrorCard(errorMessage),
                if (!_showSaved && widget.profileController.isLoadingMore)
                  _buildLoadingIndicator()
                else if (!_showSaved &&
                    widget.profileController.hasMore &&
                    myPosts.isNotEmpty)
                  Center(
                      child: TextButton(
                          onPressed: widget.profileController.loadMorePosts,
                          child: const Text('Tải thêm bài viết'))),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildProfileHeader(dynamic user) {
    if (user == null) return const SizedBox.shrink();
    final colors = CommunityTheme.of(context);
    return Container(
      color: colors.surfaceColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: 156,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 112,
                  child: ClipRect(
                      child: Container(
                          key: const ValueKey('profile-cover'),
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: colors.dark
                                      ? [
                                          CommunityTheme.primaryDarkColor,
                                          colors.coverHighlight,
                                          colors.primaryTint,
                                        ]
                                      : [
                                          CommunityTheme.brandBlue,
                                          const Color(0xFF60A5FA),
                                          const Color(0xFFBFDBFE),
                                        ])),
                          child: CustomPaint(
                              painter: _CirviaCoverWavePainter(
                                  dark: colors.dark))))),
              Positioned(
                  top: 96,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                      decoration: BoxDecoration(
                          color: colors.surfaceColor,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(24))))),
              Positioned(
                  top: 68,
                  left: 16,
                  child: Container(
                      key: const ValueKey('profile-avatar-border'),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: colors.surfaceColor,
                          shape: BoxShape.circle,
                          boxShadow: colors.dark
                              ? null
                              : const [
                                  BoxShadow(
                                      color: Color(0x140F172A),
                                      blurRadius: 12,
                                      offset: Offset(0, 4))
                                ]),
                      child: ProfileAvatar(
                          displayName: user.displayName,
                          avatarId: user.avatarId,
                          backgroundColor: colors.primarySoft,
                          foregroundColor: colors.primaryColor,
                          radius: 40))),
            ])),
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.displayName,
                  key: const ValueKey('profile-display-name'),
                  style: TextStyle(
                      fontSize: 23,
                      height: 1.2,
                      letterSpacing: -0.4,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimaryColor)),
              if (user.bio != null && user.bio.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(user.bio,
                    key: const ValueKey('profile-biography'),
                    style: TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: colors.textSupportingColor)),
              ],
              if (user.createdAt != null) ...[
                const SizedBox(height: 10),
                Row(key: const ValueKey('profile-joined-date'), children: [
                  Icon(CirviaIcons.calendar,
                      size: 15, color: colors.textSecondaryColor),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(
                          'Tham gia ${DateFormatter.formatJoinedDate(user.createdAt)}',
                          style: TextStyle(
                              color: colors.textSecondaryColor,
                              fontSize: 12.5))),
                ]),
              ],
            ])),
      ]),
    );
  }

  Widget _savedPostCard(PostModel post) => PostCardWidget(
      post: post,
      bookmarkController: widget.postController.savedPosts,
      authController: widget.authController,
      currentUserId: widget.authController.currentUser?.id,
      onEditTap: () => _navigateToEditPost(post),
      onDeleteTap: () => _confirmDeletePost(post),
      onLikeTap: () async {
        await widget.postController.toggleLike(post);
        await widget.postController.savedPosts!.refresh();
      },
      onCommentTap: () async {
        await Navigator.of(context).pushNamed('/post-detail',
            arguments: (post: post, showComments: true));
        if (mounted) await _refresh();
      },
      onPostTap: () async {
        await Navigator.of(context).pushNamed('/post-detail', arguments: post);
        if (mounted) await _refresh();
      });

  Widget _buildStatsCard(int total) => ListenableBuilder(
      listenable: widget.friendsController,
      builder: (context, _) {
        final profile = widget.profileController.publicProfile;
        final count = _isPublic
            ? profile?.friendsCount
            : widget.friendsController.totalFriends;
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final postsUnknown = widget.profileController.myPosts.isEmpty &&
            (widget.profileController.isLoading ||
                widget.profileController.errorMessage != null);
        return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SizedBox(
                key: const ValueKey('profile-statistics'),
                height: 64 * (textScale < 1 ? 1 : textScale),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          child: ProfileStatisticTile(
                              key: const ValueKey('profile-posts-statistic'),
                              value: postsUnknown ? '—' : '$total',
                              label: 'Bài viết')),
                      const SizedBox(width: 12),
                      Expanded(
                          child: ProfileFriendsStatistic(
                              count: count,
                              restricted:
                                  _isPublic && profile != null && count == null,
                              onTap: _openFriends)),
                    ])));
      });

  Future<void> _openFriends() async {
    await Navigator.of(context).pushNamed('/friends',
        arguments: _isPublic ? widget.profileController.publicUserId : null);
    if (mounted) await _refresh();
  }

  Future<void> _editProfile() async {
    final saved = await Navigator.of(context).pushNamed('/edit-profile');
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _openFriendRequests() async {
    await Navigator.of(context).pushNamed('/friend-requests');
    if (mounted) await _refresh();
  }

  Widget _buildProfileActions() {
    final target = widget.profileController.publicUserId;
    if (_isPublic && target == widget.authController.currentUser?.id) {
      return const SizedBox.shrink();
    }
    if (_isPublic && target != widget.authController.currentUser?.id) {
      if (widget.profileController.publicProfile == null) {
        return const SizedBox.shrink();
      }
      final relationship =
          widget.friendRequestController.relationshipFor(target!);
      final canMessage = relationship?.state == RelationshipState.friends &&
          relationship?.blockedByMe != true &&
          !widget.profileController.accessRestricted &&
          widget.chatController != null;
      final accepted = relationship?.state == RelationshipState.friends;
      final friendship = accepted
          ? UnfriendMenu(
              userId: target,
              controller: widget.friendsController,
              profileButton: true,
              displayName: widget.profileController.publicProfile!.displayName)
          : RelationshipActions(
              profileStyle: true,
              userId: target,
              controller: widget.friendRequestController,
              friendsOptions: UnfriendMenu(
                  userId: target, controller: widget.friendsController));
      return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: accepted
              ? SizedBox(
                  height: 48 *
                      MediaQuery.textScalerOf(context)
                          .scale(1)
                          .clamp(1, double.infinity),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: friendship),
                        if (canMessage) const SizedBox(width: 10),
                        if (canMessage)
                          Expanded(
                              child: StartChatButton(
                                  profileStyle: true,
                                  enabled: !widget.friendRequestController
                                      .isBusy(target),
                                  controller: widget.chatController!,
                                  recipientId: target))
                      ]))
              : friendship);
    }
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ProfileActionButtons(
            onEdit: _editProfile, onRequests: _openFriendRequests));
  }

  Widget _bottomNavigation() => BottomNavBar(
      currentIndex: _isPublic
          ? MainNavigationScope.maybeOf(context)?.selectedIndex ?? 0
          : _currentNavIndex,
      onTap: _onNavTap,
      onCreateTap: _navigateToCreatePost);

  Widget _buildEmptyPostsState() {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: CommunityTheme.of(context).surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CommunityTheme.of(context).borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: CommunityTheme.of(context).primaryTint,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.article_outlined,
                size: 28, color: CommunityTheme.of(context).primaryColor),
          ),
          const SizedBox(height: 14),
          Text(
            'Chưa có bài viết nào.',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: CommunityTheme.of(context).textPrimaryColor),
          ),
          const SizedBox(height: 4),
          Text(
            _isPublic
                ? 'Người dùng chưa có bài viết công khai.'
                : 'Chia sẻ suy nghĩ hoặc hình ảnh đầu tiên của bạn!',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13,
                color: CommunityTheme.of(context).textSecondaryColor),
          ),
          const SizedBox(height: 16),
          if (!_isPublic)
            ElevatedButton.icon(
              onPressed: _navigateToCreatePost,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Tạo bài viết'),
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: CircularProgressIndicator(
            color: CommunityTheme.of(context).primaryColor, strokeWidth: 2),
      ),
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CommunityTheme.of(context).errorBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CommunityTheme.of(context).errorBorderColor),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline,
              color: CommunityTheme.of(context).destructiveColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Lỗi kết nối: $error',
              style: TextStyle(
                  color: CommunityTheme.of(context).destructiveColor,
                  fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: _refresh,
            child: Text('Thử lại',
                style:
                    TextStyle(color: CommunityTheme.of(context).primaryColor)),
          ),
        ],
      ),
    );
  }
}

class _CirviaCoverWavePainter extends CustomPainter {
  final bool dark;
  const _CirviaCoverWavePainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final backWave = Path()
      ..moveTo(0, size.height * 0.62)
      ..quadraticBezierTo(size.width * 0.3, size.height * 0.92,
          size.width * 0.62, size.height * 0.48)
      ..quadraticBezierTo(
          size.width * 0.85, size.height * 0.2, size.width, size.height * 0.35)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      backWave,
      Paint()
        ..color = (dark ? const Color(0xFF93C5FD) : Colors.white)
            .withValues(alpha: dark ? 0.12 : 0.24),
    );

    final frontWave = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(size.width * 0.42, size.height * 0.36,
          size.width * 0.76, size.height * 0.72)
      ..quadraticBezierTo(
          size.width * 0.9, size.height * 0.84, size.width, size.height * 0.66)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      frontWave,
      Paint()
        ..color = (dark ? const Color(0xFF60A5FA) : Colors.white)
            .withValues(alpha: dark ? 0.16 : 0.32),
    );
  }

  @override
  bool shouldRepaint(_CirviaCoverWavePainter oldDelegate) =>
      dark != oldDelegate.dark;
}
