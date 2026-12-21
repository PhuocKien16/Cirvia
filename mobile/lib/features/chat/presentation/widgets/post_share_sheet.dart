import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../controllers/post_share_controller.dart';

Future<void> showPostShareSheet(
    BuildContext context, PostShareController controller) async {
  final messenger = ScaffoldMessenger.of(context),
      navigator = Navigator.of(context);
  final conversation = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: CommunityTheme.of(context).surfaceColor,
      builder: (_) => PostShareSheet(controller: controller));
  controller.dispose();
  if (conversation != null && context.mounted) {
    messenger.showSnackBar(
        const SnackBar(content: Text('Đã gửi bài viết qua tin nhắn')));
    await navigator.pushNamed('/chat-conversation', arguments: conversation);
  }
}

class PostShareSheet extends StatefulWidget {
  final PostShareController controller;
  const PostShareSheet({super.key, required this.controller});
  @override
  State<PostShareSheet> createState() => _PostShareSheetState();
}

class _PostShareSheetState extends State<PostShareSheet> {
  PostShareController get c => widget.controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: c,
      builder: (context, _) => PopScope(
          canPop: !c.sending,
          child: Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: SizedBox(
                  height: c.choosing
                      ? MediaQuery.sizeOf(context).height * .65
                      : 190,
                  child: Column(children: [
                    Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  c.choosing
                                      ? 'Gửi qua tin nhắn'
                                      : 'Chia sẻ bài viết',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: CommunityTheme.of(context)
                                          .textPrimaryColor))),
                          IconButton(
                              tooltip: 'Đóng',
                              onPressed: c.sending
                                  ? null
                                  : () => Navigator.pop(context),
                              icon: const Icon(Icons.close)),
                        ])),
                    if (!c.choosing)
                      ListTile(
                          leading: Icon(Icons.send_rounded,
                              color: CommunityTheme.of(context).primaryColor),
                          title: const Text('Gửi qua tin nhắn'),
                          subtitle:
                              const Text('Chọn một người bạn trên Cirvia'),
                          onTap: c.current ? c.choose : null)
                    else ...[
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          child: TextField(
                              enabled: !c.sending,
                              onChanged: c.search,
                              decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.search),
                                  hintText: 'Tìm bạn bè...'))),
                      Expanded(child: _friends()),
                      if (c.sendError != null)
                        Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 6),
                            child: Text(c.sendError!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: CommunityTheme.of(context)
                                        .textSecondaryColor,
                                    fontSize: 13))),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                  onPressed: c.selectedId == null ||
                                          c.sending ||
                                          !c.current
                                      ? null
                                      : () async {
                                          final result = await c.send();
                                          if (result != null &&
                                              context.mounted) {
                                            Navigator.pop(context, result);
                                          }
                                        },
                                  style: FilledButton.styleFrom(
                                      backgroundColor: CommunityTheme.brandBlue,
                                      minimumSize: const Size.fromHeight(48)),
                                  icon: c.sending
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white))
                                      : const Icon(Icons.send_rounded,
                                          size: 18),
                                  label: Text(c.sending
                                      ? 'Đang gửi...'
                                      : c.sendError == null
                                          ? 'Gửi bài viết'
                                          : 'Thử gửi lại')))),
                    ],
                  ])))));

  Widget _friends() {
    if (c.loading && c.items.isEmpty) {
      return Center(
          child: CircularProgressIndicator(
              color: CommunityTheme.of(context).primaryColor));
    }
    if (c.error != null && c.items.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(c.error!, textAlign: TextAlign.center),
                TextButton(
                    onPressed: c.current ? c.load : null,
                    child: const Text('Thử lại'))
              ])));
    }
    if (c.items.isEmpty) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                  c.query.trim().isEmpty
                      ? 'Chưa có bạn bè để gửi bài viết.'
                      : 'Không tìm thấy bạn bè phù hợp.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: CommunityTheme.of(context).textSecondaryColor))));
    }
    return ListView.builder(
        itemCount: c.items.length + 1,
        itemBuilder: (context, index) {
          if (index == c.items.length) {
            return c.error != null || c.hasMore
                ? Center(
                    child: TextButton(
                        onPressed: c.loading || c.sending
                            ? null
                            : () => c.load(more: true),
                        child: Text(c.loading
                            ? 'Đang tải...'
                            : c.error != null
                                ? 'Tải thêm thất bại · Thử lại'
                                : 'Xem thêm bạn bè')))
                : const SizedBox.shrink();
          }
          final friend = c.items[index],
              selected = c.selectedId == friend.userId;
          return ListTile(
              key: ValueKey('share-friend-${friend.userId}'),
              selected: selected,
              selectedTileColor: CommunityTheme.of(context).primarySoft,
              leading: ProfileAvatar(
                  displayName: friend.displayName, avatarId: friend.avatarId),
              title: Text(friend.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: CommunityTheme.of(context).textPrimaryColor,
                      fontWeight: FontWeight.w600)),
              trailing: Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected
                      ? CommunityTheme.of(context).primaryColor
                      : CommunityTheme.of(context).textSecondaryColor),
              onTap: c.sending ? null : () => c.select(friend.userId));
        });
  }
}
