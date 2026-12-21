import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../controllers/story_viewer_controller.dart';
import '../widgets/story_viewer_frame.dart';

class StoryViewerScreen extends StatefulWidget {
  final StoryViewerController controller;
  const StoryViewerScreen({super.key, required this.controller});
  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with WidgetsBindingObserver {
  final _reply = TextEditingController();
  bool _foreground = true, _closing = false, _modal = false;
  StoryViewerController get c => widget.controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) c.load();
    });
  }

  void _changed() {
    if (c.completed && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    c.setActive(
        _foreground && (_modal || (ModalRoute.of(context)?.isCurrent ?? true)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    c.setActive(
        _foreground && (_modal || (ModalRoute.of(context)?.isCurrent ?? true)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_changed);
    c.dispose();
    _reply.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    _modal = true;
    c.pause(true);
    final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Xóa tin?'),
                content: const Text('Bạn bè sẽ không thể xem tin này nữa.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Hủy')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Xóa')),
                ]));
    _modal = false;
    if (!mounted) return;
    if (accepted == true) {
      final deleted = await c.delete();
      if (!mounted) return;
      if (deleted) {
        Navigator.of(context).pop();
      } else {
        c.pause(false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(c.error ?? 'Tin đã hết hạn hoặc không còn khả dụng')));
      }
    } else {
      c.pause(false);
    }
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final story = c.detail, colors = CommunityTheme.of(context);
            if (c.loading) {
              return Scaffold(
                  backgroundColor: colors.backgroundColor,
                  appBar: AppBar(leading: const BackButton()),
                  body: const Center(child: CircularProgressIndicator()));
            }
            if (!c.available || story == null) {
              return Scaffold(
                  appBar: AppBar(leading: const BackButton()),
                  body: Center(
                      child: Padding(
                          padding: const EdgeInsets.all(24),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Text('Tin đã hết hạn hoặc không còn khả dụng',
                                textAlign: TextAlign.center),
                            if (c.current)
                              TextButton(
                                  onPressed: () => c.load(restore: true),
                                  child: const Text('Thử lại')),
                          ]))));
            }
            final age = story.serverNow.difference(story.createdAt),
                ageLabel = age.inHours > 0
                    ? '${age.inHours} giờ trước'
                    : age.inMinutes > 0
                        ? '${age.inMinutes} phút trước'
                        : 'Vừa xong';
            return StoryViewerFrame(
                identity: story.id,
                displayName: story.author.displayName,
                ageLabel: ageLabel,
                avatarUrl: story.author.avatarUrl,
                available: c.available,
                canReply: !c.own,
                sending: c.sending,
                replyController: _reply,
                onReply: c.reply,
                onDismiss: () => Navigator.of(context).pop(),
                onNext: c.next,
                onPrevious: c.previous,
                onPauseChanged: (paused) =>
                    c.pause(paused || _modal || c.deleting),
                onReplied: () =>
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: const Text('Đã gửi qua tin nhắn'),
                        action: SnackBarAction(
                            label: 'Mở Chat',
                            onPressed: () async {
                              final id = c.sentConversation;
                              if (id == null) return;
                              c.setActive(false);
                              await Navigator.of(context).pushNamed(
                                  '/chat-conversation',
                                  arguments: id);
                              if (mounted) c.setActive(true);
                            }))),
                ownerActions: c.own
                    ? PopupMenuButton<String>(
                        tooltip: 'Tùy chọn tin',
                        onOpened: () {
                          _modal = true;
                          c.pause(true);
                        },
                        onCanceled: () {
                          _modal = false;
                          c.pause(false);
                        },
                        onSelected: (value) {
                          if (value == 'delete') _delete();
                        },
                        itemBuilder: (_) => [
                              PopupMenuItem<String>(
                                  enabled: false,
                                  child:
                                      Text('${story.seenCount ?? 0} lượt xem')),
                              const PopupMenuItem<String>(
                                  value: 'delete', child: Text('Xóa tin')),
                            ])
                    : null,
                progress: c.segments,
                media: Stack(fit: StackFit.expand, children: [
                  if (c.video != null)
                    Center(
                        child: AspectRatio(
                            aspectRatio: c.video!.value.aspectRatio,
                            child: VideoPlayer(c.video!)))
                  else if (c.image != null)
                    Image.memory(c.image!, fit: BoxFit.contain,
                        errorBuilder: (context, error, trace) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) c.invalidate();
                      });
                      return const SizedBox.shrink();
                    }),
                  if (story.caption != null)
                    Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: colors.surfaceColor,
                                borderRadius: BorderRadius.circular(12)),
                            child: Text(story.caption!,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: colors.textPrimaryColor)))),
                ]));
          }));
}
