import 'dart:async';
import '../../../appeals/presentation/widgets/content_inbox_section.dart';
import 'package:flutter/material.dart';
import '../../../chat/presentation/controllers/chat_inbox_controller.dart';
import '../../../chat/presentation/widgets/chat_conversation_list.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_count_chip.dart';
import '../../../../shared/widgets/community_segments.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../domain/models/friend_notification_model.dart';
import '../controllers/friend_notification_controller.dart';
import '../widgets/friend_notification_card.dart';

class NotificationsScreen extends StatefulWidget {
  final FriendNotificationController controller;
  final ChatInboxController? chatController;
  const NotificationsScreen(
      {super.key, required this.controller, this.chatController});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _active = true;
  bool _visible = false;
  bool _initialLoading = true;
  final _opening = <int>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_active && _visible) _refresh();
    });
  }

  Future<void> _refresh({bool force = false}) async {
    await Future.wait([
      widget.controller.refresh(force: force),
      if (widget.controller.content != null)
        widget.controller.content!.refresh(),
      if (widget.controller.content != null)
        widget.controller.content!.refreshActivity(),
      widget.controller.loadCount(force: force),
      if (widget.chatController != null) widget.chatController!.refresh(),
    ]);
    if (mounted && _initialLoading) setState(() => _initialLoading = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible && !_visible && _active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visible && _active) _refresh();
      });
    }
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active && _visible) _refresh(force: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _open(FriendNotificationModel n) async {
    if (widget.controller.isReading(n.id) || !_opening.add(n.id)) return;
    try {
      final read = await widget.controller.markRead(n.id);
      if (!mounted) return;
      if (!read) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(widget.controller.actionError ??
                'Không thể mở thông báo. Vui lòng thử lại.')));
        return;
      }
      if (n.type == FriendNotificationType.request) {
        if (n.actionable) {
          await Navigator.of(context).pushNamed('/friend-requests');
        } else {
          await Navigator.of(context).pushNamed('/incoming-request',
              arguments: (n.requestId, n.requestVersion));
        }
      } else {
        await Navigator.of(context)
            .pushNamed('/public-profile', arguments: n.actor.id);
      }
    } finally {
      _opening.remove(n.id);
    }
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => DefaultTabController(
          length: 2,
          child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final c = widget.controller;
                return Scaffold(
                  appBar: AppBar(
                      leading: BackButton(
                          onPressed: () => Navigator.of(context).maybePop()),
                      title: const Text('Thông báo', maxLines: 2),
                      actions: [
                        Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: ConstrainedBox(
                                constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * .4),
                                child: CommunityCountChip(
                                    count: c.countError == null
                                        ? c.unreadCount
                                        : null,
                                    label: 'chưa đọc')))
                      ]),
                  body: SafeArea(
                      top: false,
                      child: Column(children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text('Cập nhật mới nhất của bạn',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: CommunityTheme.of(context)
                                            .textSecondaryColor)))),
                        const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: CommunitySegments(
                                labels: ['Tất cả', 'Tin nhắn'])),
                        const SizedBox(height: 12),
                        Expanded(
                            child: TabBarView(children: [
                          _list(false),
                          widget.chatController == null
                              ? const Center(
                                  child: Text(
                                      'Không thể tải tin nhắn trong phiên này.'))
                              : ChatConversationList(
                                  controller: widget.chatController!)
                        ])),
                      ])),
                );
              })));

  Widget _list(bool unreadOnly) {
    final c = widget.controller;
    final items =
        c.items.where((n) => !unreadOnly || n.readAt == null).toList();
    final initial = c.items.isEmpty && (_initialLoading || c.loading);
    final completeUnread =
        !c.hasMore && c.unreadCount == 0 && c.countError == null;
    return RefreshIndicator(
        onRefresh: () => _refresh(force: true),
        child: ListView(
          key: PageStorageKey('notifications-${unreadOnly ? 'unread' : 'all'}'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            if (c.content != null) ContentInboxSection(controller: c.content!),
            if (initial)
              const _NotificationSkeletons()
            else if (c.loading)
              const LinearProgressIndicator(),
            if (c.error != null)
              CommunityListState(
                  message: c.error!,
                  icon: Icons.wifi_off_outlined,
                  onRetry: () => _refresh(force: true)),
            if (c.countError != null)
              CommunityListState(
                  message: c.countError!,
                  icon: Icons.sync_problem_outlined,
                  onRetry: () => c.loadCount(force: true)),
            if (unreadOnly && c.hasMore && !initial)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                      'Hiển thị thông báo chưa đọc trong các trang đã tải. Xem thêm để kiểm tra các trang tiếp theo.',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color:
                              CommunityTheme.of(context).textSecondaryColor))),
            if (!initial &&
                c.error == null &&
                items.isEmpty &&
                (c.content == null ||
                    (c.content!.items.isEmpty &&
                        c.content!.activities.isEmpty &&
                        !c.content!.activityLoading &&
                        c.content!.activityError == null &&
                        !c.content!.loading &&
                        c.content!.error == null)))
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                  child: Column(children: [
                    CircleAvatar(
                        radius: 30,
                        backgroundColor: CommunityTheme.of(context).primarySoft,
                        child: Icon(Icons.notifications_none_rounded,
                            size: 30,
                            color: CommunityTheme.of(context).primaryColor)),
                    const SizedBox(height: 16),
                    Text(
                        !unreadOnly
                            ? 'Bạn chưa có thông báo nào'
                            : completeUnread
                                ? 'Bạn đã xem hết thông báo'
                                : c.hasMore
                                    ? 'Chưa có thông báo chưa đọc trong phần đã tải'
                                    : 'Cần cập nhật trạng thái thông báo',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color:
                                CommunityTheme.of(context).textPrimaryColor)),
                    const SizedBox(height: 8),
                    if (!unreadOnly)
                      Text(
                          'Lời mời kết bạn và cập nhật kết nối sẽ xuất hiện tại đây.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: CommunityTheme.of(context)
                                  .textSecondaryColor)),
                    if (unreadOnly && !c.hasMore && !completeUnread)
                      TextButton(
                          onPressed: () => _refresh(force: true),
                          child: const Text('Thử lại')),
                  ])),
            for (final n in items)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FriendNotificationCard(
                      key: ValueKey('friend-notification-${n.id}'),
                      notification: n,
                      opening: c.isReading(n.id),
                      onOpen: () => _open(n))),
            if (c.loadingMore)
              const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                      child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2))))
            else if (c.moreError != null)
              TextButton(
                  onPressed: c.loadMore, child: Text('${c.moreError}\nThử lại'))
            else if (c.hasMore)
              TextButton(
                  onPressed: c.loading ? null : c.loadMore,
                  child: const Text('Xem thêm')),
            if (!initial)
              TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed('/friend-requests'),
                  child: const Text('Lời mời kết bạn')),
          ],
        ));
  }
}

class _NotificationSkeletons extends StatelessWidget {
  const _NotificationSkeletons();
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Đang tải thông báo',
      child: Column(
          children: List.generate(
              3,
              (_) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: CommunityTheme.of(context).surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: CommunityTheme.of(context).borderColor)),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                            radius: 23,
                            backgroundColor:
                                CommunityTheme.of(context).primaryTint),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              for (final width in [0.6, 1.0, 0.8, 0.35])
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: FractionallySizedBox(
                                        widthFactor: width,
                                        child: Container(
                                            height: 12,
                                            decoration: BoxDecoration(
                                                color:
                                                    CommunityTheme.of(context)
                                                        .primaryTint,
                                                borderRadius:
                                                    BorderRadius.circular(4)))))
                            ]))
                      ])))));
}
