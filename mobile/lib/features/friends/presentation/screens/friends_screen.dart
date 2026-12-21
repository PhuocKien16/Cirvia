import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_search_field.dart';
import '../../../../shared/widgets/community_count_chip.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import '../controllers/friends_controller.dart';
import '../widgets/friend_card.dart';

class FriendsScreen extends StatefulWidget {
  final FriendsController controller;
  final bool disposeController;
  const FriendsScreen(
      {super.key, required this.controller, this.disposeController = false});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _input;
  final _scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _input = TextEditingController(text: widget.controller.query);
    widget.controller.addListener(_syncQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.refresh();
  }

  void _syncQuery() {
    if (widget.controller.query.isEmpty && _input.text.trim().isNotEmpty) {
      _input.clear();
    }
  }

  void _change(String value) {
    if (_scroll.hasClients && value.trim() != widget.controller.query) {
      _scroll.jumpTo(0);
    }
    widget.controller.setQuery(value);
  }

  Future<void> _searchUsers() async {
    await Navigator.of(context).pushNamed('/search');
    if (mounted) await widget.controller.refresh();
  }

  void _nav(int index) {
    if (index == 0) Navigator.of(context).pushReplacementNamed('/feed');
    if (index == 1) Navigator.of(context).pushReplacementNamed('/search');
    if (index == 4) Navigator.of(context).pushReplacementNamed('/profile');
    if (index == 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tính năng Tin nhắn đang được phát triển')));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_syncQuery);
    _input.dispose();
    _scroll.dispose();
    if (widget.disposeController) widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Bạn bè'), actions: [
              ListenableBuilder(
                  listenable: widget.controller,
                  builder: (context, _) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Center(
                          child: CommunityCountChip(
                              count: widget.controller.totalFriends,
                              label: 'bạn bè')))),
              if (widget.controller.isOwnList)
                IconButton(
                    tooltip: 'Lời mời kết bạn',
                    icon: const Icon(Icons.person_add_alt_1),
                    onPressed: () async {
                      await Navigator.of(context).pushNamed('/friend-requests');
                      if (mounted) await widget.controller.refresh();
                    }),
            ]),
            bottomNavigationBar: !widget.controller.isOwnList
                ? null
                : BottomNavBar(
                    currentIndex: 4,
                    onTap: _nav,
                    onCreateTap: () =>
                        Navigator.of(context).pushNamed('/create-post')),
            body: SafeArea(
                child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final c = widget.controller;
                      final friends = c.friends;
                      Widget? state;
                      if (!c.validQuery && c.error == null) {
                        state =
                            _state('Nhập ít nhất 2 ký tự để tìm kiếm bạn bè.');
                      } else if (c.loading && friends.isEmpty) {
                        state =
                            const Center(child: CircularProgressIndicator());
                      } else if (friends.isEmpty && c.error == null) {
                        state = c.query.isNotEmpty
                            ? _state('Không tìm thấy bạn bè phù hợp.')
                            : _state(
                                c.isOwnList
                                    ? 'Bạn chưa có bạn bè nào.'
                                    : 'Chưa có bạn bè để hiển thị.',
                                description:
                                    'Khám phá và kết nối với những người dùng khác trên Cirvia.',
                                discover: c.isOwnList);
                      }
                      return Column(children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: CommunitySearchField(
                              controller: _input,
                              hintText: 'Tìm kiếm bạn bè...',
                              onChanged: _change,
                              onClear: () {
                                _input.clear();
                                _change('');
                              },
                            )),
                        if (c.totalFriends == null)
                          Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                      c.error != null
                                          ? 'Không thể xem danh sách bạn bè.'
                                          : 'Đang cập nhật số bạn bè...',
                                      style: TextStyle(
                                          color: CommunityTheme.of(context)
                                              .textSecondaryColor)))),
                        Expanded(
                            child: RefreshIndicator(
                                onRefresh: c.refresh,
                                child: CustomScrollView(
                                  controller: _scroll,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  slivers: [
                                    if (c.actionError != null)
                                      SliverToBoxAdapter(
                                          child: _error(
                                              c.actionError!, c.refresh)),
                                    if (c.error != null)
                                      SliverToBoxAdapter(
                                          child: _error(c.error!, c.refresh)),
                                    if (state != null)
                                      SliverFillRemaining(
                                          hasScrollBody: false,
                                          child: Center(child: state))
                                    else ...[
                                      if (c.loading)
                                        const SliverToBoxAdapter(
                                            child: LinearProgressIndicator()),
                                      if (c.query.isNotEmpty &&
                                          c.matchedTotal != null)
                                        SliverToBoxAdapter(
                                            child: Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                        20, 0, 20, 8),
                                                child: Text(
                                                    '${c.matchedTotal} kết quả phù hợp'))),
                                      SliverPadding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16),
                                          sliver: SliverList.builder(
                                            itemCount: friends.length,
                                            itemBuilder: (_, index) => Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 12),
                                                child: FriendCard(
                                                    key: ValueKey(
                                                        friends[index].userId),
                                                    friend: friends[index],
                                                    controller: c)),
                                          )),
                                      SliverToBoxAdapter(
                                          child: Padding(
                                              padding: const EdgeInsets.all(16),
                                              child: c.loadingMore
                                                  ? const Center(
                                                      child:
                                                          CircularProgressIndicator())
                                                  : c.moreError != null
                                                      ? _error(c.moreError!,
                                                          c.loadMore)
                                                      : c.hasMore
                                                          ? Center(
                                                              child: OutlinedButton.icon(
                                                                  onPressed: c
                                                                          .loading
                                                                      ? null
                                                                      : c
                                                                          .loadMore,
                                                                  icon: const Icon(
                                                                      Icons
                                                                          .expand_more),
                                                                  label: const Text(
                                                                      'Xem thêm')))
                                                          : const SizedBox
                                                              .shrink())),
                                    ],
                                  ],
                                ))),
                      ]);
                    })),
          ));
  Widget _state(String text, {String? description, bool discover = false}) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        CommunityListState(message: text, description: description),
        if (discover)
          OutlinedButton.icon(
              onPressed: _searchUsers,
              icon: const Icon(Icons.explore_outlined),
              label: const Text('Khám phá người dùng')),
      ]);

  Widget _error(String message, VoidCallback retry) => CommunityListState(
      icon: Icons.wifi_off_outlined, message: message, onRetry: retry);
}
