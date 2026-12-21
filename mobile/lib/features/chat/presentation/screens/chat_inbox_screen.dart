import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_count_chip.dart';
import '../../../../shared/widgets/bottom_nav_bar.dart';
import '../controllers/chat_inbox_controller.dart';
import '../widgets/chat_conversation_list.dart';

class ChatInboxScreen extends StatefulWidget {
  final ChatInboxController controller;
  const ChatInboxScreen({super.key, required this.controller});
  @override
  State<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends State<ChatInboxScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(builder: (context) {
        final colors = CommunityTheme.of(context);
        return Scaffold(
            backgroundColor: colors.backgroundColor,
            appBar: AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: colors.backgroundColor,
                titleSpacing: 16,
                title: Row(children: [
                  Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                          color: colors.primaryTint,
                          borderRadius: BorderRadius.circular(12)),
                      child: Icon(CirviaIcons.messages,
                          size: 21, color: colors.primaryColor)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('Tin nhắn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: colors.textPrimaryColor)))
                ]),
                actions: [
                  ValueListenableBuilder<int?>(
                      valueListenable: widget.controller.unreadTotal,
                      builder: (context, count, _) =>
                          CommunityCountChip(count: count, label: 'chưa đọc')),
                  Padding(
                      padding: const EdgeInsets.only(left: 4, right: 12),
                      child: Material(
                          color: colors.surfaceColor,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: IconButton(
                              tooltip: 'Nhắn tin với bạn bè',
                              icon: Icon(CirviaIcons.newMessage,
                                  size: 21, color: colors.primaryColor),
                              onPressed: () =>
                                  Navigator.of(context).pushNamed('/friends'))))
                ]),
            body: SafeArea(
                top: false,
                child: Column(children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                      child: TextField(
                          controller: _search,
                          onChanged: (value) => setState(() => _query = value),
                          style: TextStyle(
                              fontSize: 14.5, color: colors.textPrimaryColor),
                          decoration: InputDecoration(
                              prefixIcon: Icon(CirviaIcons.search,
                                  size: 20, color: colors.textSecondaryColor),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Xóa tìm kiếm',
                                      icon: Icon(CirviaIcons.close,
                                          size: 18,
                                          color: colors.textSecondaryColor),
                                      onPressed: () {
                                        _search.clear();
                                        setState(() => _query = '');
                                      }),
                              hintText: 'Tìm cuộc trò chuyện đã tải',
                              hintStyle: TextStyle(
                                  fontSize: 14, color: colors.textMutedColor),
                              filled: true,
                              fillColor: colors.elevatedSurfaceColor,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none),
                              enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide(
                                      color: colors.primaryColor,
                                      width: 1.5))))),
                  Expanded(
                      child: ChatConversationList(
                          controller: widget.controller, query: _query)),
                ])),
            bottomNavigationBar: BottomNavBar(
                currentIndex: 3,
                onCreateTap: () =>
                    Navigator.of(context).pushNamed('/create-post'),
                onTap: (index) {
                  if (index == 0) {
                    Navigator.of(context).pushReplacementNamed('/feed');
                  }
                  if (index == 1) Navigator.of(context).pushNamed('/search');
                  if (index == 3) widget.controller.refresh();
                  if (index == 4) Navigator.of(context).pushNamed('/profile');
                }));
      });
}
