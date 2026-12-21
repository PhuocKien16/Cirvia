import 'package:flutter/material.dart';
import '../../../../shared/widgets/community_page.dart';
import '../controllers/friend_request_controller.dart';
import '../widgets/friend_request_card.dart';

class IncomingRequestScreen extends StatefulWidget {
  final FriendRequestController controller;
  final int requestId;
  final int requestVersion;
  const IncomingRequestScreen(
      {super.key,
      required this.controller,
      required this.requestId,
      required this.requestVersion});
  @override
  State<IncomingRequestScreen> createState() => _IncomingRequestScreenState();
}

class _IncomingRequestScreenState extends State<IncomingRequestScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() => widget.controller
      .loadIncomingRequest(widget.requestId, widget.requestVersion);
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('Lời mời kết bạn')),
            body: ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  final c = widget.controller;
                  return RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (c.detailLoading)
                            const LinearProgressIndicator()
                          else if (c.detail != null)
                            FriendRequestCard(
                                request: c.detail!,
                                incoming: true,
                                controller: c)
                          else
                            Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                    c.detailError ??
                                        'Lời mời đã được xử lý. Danh sách bạn bè đã được cập nhật.',
                                    textAlign: TextAlign.center)),
                          if (c.detailError != null)
                            TextButton(
                                onPressed: _refresh,
                                child: const Text('Thử lại')),
                          TextButton(
                              onPressed: () => Navigator.of(context)
                                  .pushNamed('/friend-requests'),
                              child: const Text('Xem tất cả lời mời')),
                          TextButton(
                              onPressed: () =>
                                  Navigator.of(context).pushNamed('/friends'),
                              child: const Text('Xem bạn bè')),
                        ],
                      ));
                }),
          ));
}
