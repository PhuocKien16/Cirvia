import 'package:flutter/material.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_count_chip.dart';
import '../../../../shared/widgets/community_segments.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../controllers/friend_request_controller.dart';
import '../widgets/friend_request_card.dart';

class FriendRequestsScreen extends StatefulWidget {
  final FriendRequestController controller;
  const FriendRequestsScreen({super.key, required this.controller});
  @override
  State<FriendRequestsScreen> createState() => _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends State<FriendRequestsScreen>
    with WidgetsBindingObserver {
  bool _hasLoaded = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    await widget.controller.refreshLists();
    if (mounted) setState(() => _hasLoaded = true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
                title: const Text('Lời mời kết bạn', maxLines: 2),
                actions: [
                  ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final incoming = widget.controller.incoming;
                        return Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: Center(
                                child: CommunityCountChip(
                                    count: _hasLoaded && incoming.error == null
                                        ? incoming.total
                                        : null,
                                    label: 'lời mời')));
                      }),
                ]),
            body: SafeArea(
                child: Column(children: [
              const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: CommunitySegments(labels: ['Đã nhận', 'Đã gửi'])),
              Expanded(
                  child: ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) =>
                          TabBarView(children: [_list(true), _list(false)]))),
            ])),
          )));

  Widget _list(bool incoming) {
    final state =
        incoming ? widget.controller.incoming : widget.controller.outgoing;
    final requests = state.items;
    return RefreshIndicator(
      onRefresh: () => widget.controller.loadRequests(incoming: incoming),
      child: ListView(
        key: PageStorageKey(
            incoming ? 'incoming-requests' : 'outgoing-requests'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (state.loading) const LinearProgressIndicator(),
          if (state.error != null)
            _error(state.error!,
                () => widget.controller.loadRequests(incoming: incoming)),
          if (state.loading && requests.isEmpty)
            const CommunityListState(
                message: 'Đang tải lời mời...', loading: true)
          else if (requests.isEmpty && state.error == null)
            CommunityListState(
                message: incoming
                    ? 'Bạn chưa có lời mời kết bạn nào.'
                    : 'Bạn chưa gửi lời mời kết bạn nào.'),
          for (final request in requests)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FriendRequestCard(
                    key: ValueKey(request.id),
                    request: request,
                    incoming: incoming,
                    controller: widget.controller)),
          if (state.loadingMore)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()))
          else if (state.moreError != null)
            _error(
                state.moreError!,
                () => widget.controller
                    .loadRequests(incoming: incoming, refresh: false))
          else if (state.hasMore)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                    child: OutlinedButton.icon(
                        onPressed: state.loading
                            ? null
                            : () => widget.controller.loadRequests(
                                incoming: incoming, refresh: false),
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Xem thêm')))),
        ],
      ),
    );
  }

  Widget _error(String message, VoidCallback retry) => CommunityListState(
      icon: Icons.wifi_off_outlined, message: message, onRetry: retry);
}
