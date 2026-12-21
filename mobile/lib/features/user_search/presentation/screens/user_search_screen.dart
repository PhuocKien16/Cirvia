import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_search_field.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../controllers/user_search_controller.dart';
import '../widgets/user_search_card.dart';

class UserSearchScreen extends StatefulWidget {
  final UserSearchController controller;
  const UserSearchScreen({super.key, required this.controller});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  late final TextEditingController _input;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _input = TextEditingController(text: widget.controller.query);
    widget.controller.addListener(_syncClearedQuery);
  }

  void _syncClearedQuery() {
    if (widget.controller.query.isEmpty && _input.text.trim().isNotEmpty) {
      _input.clear();
    }
  }

  void _changeQuery(String value) {
    if (value.trim() != widget.controller.query && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
    widget.controller.setQuery(value);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncClearedQuery);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => Scaffold(
            appBar: AppBar(
                title: const Text('Khám phá mọi người', maxLines: 2),
                actions: [
                  IconButton(
                      tooltip: 'Bạn bè',
                      icon: const Icon(CirviaIcons.friends, size: 22),
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/friends')),
                  IconButton(
                      tooltip: 'Lời mời kết bạn',
                      icon: const Icon(CirviaIcons.friendRequest, size: 22),
                      onPressed: () =>
                          Navigator.of(context).pushNamed('/friend-requests')),
                  const SizedBox(width: 4),
                ]),
            body: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: CommunitySearchField(
                    controller: _input,
                    hintText: 'Tìm kiếm người dùng...',
                    onChanged: _changeQuery,
                    onClear: () {
                      _input.clear();
                      _changeQuery('');
                    },
                  ),
                ),
                Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Kết quả tìm kiếm',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.1,
                                color: CommunityTheme.of(context)
                                    .textSecondaryColor)))),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final controller = widget.controller;
                      final users = controller.users;
                      Widget? state;
                      if (controller.query.isEmpty) {
                        state = _state(Icons.people_outline,
                            'Nhập tên để tìm kiếm bạn bè trên Cirvia.');
                      } else if (!controller.canSearch &&
                          controller.error == null) {
                        state = _state(
                            Icons.search, 'Nhập ít nhất 2 ký tự để tìm kiếm.');
                      } else if (controller.isLoading && users.isEmpty) {
                        state = const CommunityListState(
                            message: 'Đang tìm kiếm...', loading: true);
                      } else if (users.isEmpty && controller.error == null) {
                        state = _state(Icons.person_search_outlined,
                            'Không tìm thấy người dùng phù hợp.');
                      }

                      return RefreshIndicator(
                        onRefresh: controller.refresh,
                        child: CustomScrollView(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          slivers: [
                            if (controller.error != null)
                              SliverToBoxAdapter(
                                child: _error(
                                    controller.error!, controller.refresh),
                              ),
                            if (state != null)
                              SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(child: state))
                            else ...[
                              if (controller.isLoading)
                                const SliverToBoxAdapter(
                                    child: LinearProgressIndicator()),
                              SliverPadding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                sliver: SliverList.builder(
                                  itemCount: users.length,
                                  itemBuilder: (context, index) {
                                    final user = users[index];
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: UserSearchCard(
                                        key: ValueKey(user.id),
                                        user: user,
                                        relationships: controller.relationships,
                                        onTap: () {
                                          FocusScope.of(context).unfocus();
                                          Navigator.of(context).pushNamed(
                                              '/public-profile',
                                              arguments: user.id);
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: controller.isLoadingMore
                                      ? const Center(
                                          child: CircularProgressIndicator())
                                      : controller.moreError != null
                                          ? _error(controller.moreError!,
                                              controller.loadMore)
                                          : controller.hasMore
                                              ? Center(
                                                  child: OutlinedButton.icon(
                                                    onPressed: controller
                                                            .isLoading
                                                        ? null
                                                        : controller.loadMore,
                                                    icon: const Icon(
                                                        Icons.expand_more),
                                                    label:
                                                        const Text('Xem thêm'),
                                                  ),
                                                )
                                              : users.isEmpty
                                                  ? const SizedBox.shrink()
                                                  : Center(
                                                      child: Text(
                                                        'Đã hiển thị tất cả kết quả.',
                                                        style: TextStyle(
                                                            color: CommunityTheme
                                                                    .of(context)
                                                                .textSecondaryColor),
                                                      ),
                                                    ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ),
          ));

  Widget _state(IconData icon, String message) =>
      CommunityListState(icon: icon, message: message);

  Widget _error(String message, VoidCallback retry) => CommunityListState(
      icon: Icons.wifi_off_outlined, message: message, onRetry: retry);
}
