import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/cirvia_status_pill.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../controllers/chat_conversation_controller.dart';
import '../controllers/chat_media_controller.dart';
import '../widgets/chat_conversation_list.dart';
import '../widgets/chat_message_bubble.dart';
import '../widgets/conversation_intro.dart';
import '../widgets/chat_emoji_picker.dart';
import '../widgets/chat_media_tile.dart';
import '../widgets/chat_media_queue.dart';
import '../widgets/shared_post_card.dart';
import '../controllers/chat_shared_posts_controller.dart';
import '../controllers/chat_voice_controller.dart';
import '../widgets/chat_voice_panel.dart';
import '../widgets/chat_audio_card.dart';
import '../widgets/story_reply_card.dart';
import '../controllers/chat_story_replies_controller.dart';
import '../../domain/models/chat_models.dart';

class ChatConversationScreen extends StatefulWidget {
  final ChatConversationController controller;
  final ChatMediaController? mediaController;
  final ChatSharedPostsController? sharedPosts;
  final ChatVoiceController? voiceController;
  final ChatStoryRepliesController? storyReplies;
  const ChatConversationScreen(
      {super.key,
      required this.controller,
      this.mediaController,
      this.sharedPosts,
      this.voiceController,
      this.storyReplies});
  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen>
    with WidgetsBindingObserver {
  final _text = TextEditingController(),
      _scroll = ScrollController(),
      _focus = FocusNode();
  bool _active = true, _readScheduled = false, _showEmoji = false;
  bool _visible = false, _submitting = false;
  ChatConversationController get c => widget.controller;
  ChatMediaController? get media => widget.mediaController;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_changed);
    _scroll.addListener(_scrolled);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) c.refresh();
    });
  }

  void _scrolled() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 180) c.loadOlder();
    _changed();
  }

  void _changed() {
    if (_readScheduled ||
        !_active ||
        !mounted ||
        c.loading ||
        c.readError != null ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    if (_scroll.hasClients && _scroll.offset > 60) return;
    _readScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readScheduled = false;
      if (mounted &&
          _active &&
          (!_scroll.hasClients || _scroll.offset <= 60) &&
          (ModalRoute.of(context)?.isCurrent ?? true)) {
        c.markRead();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    widget.sharedPosts?.setActive(_active && _visible);
    widget.storyReplies?.setActive(_active && _visible);
    media?.setPlaybackActive(_active && _visible);
    if (state != AppLifecycleState.inactive ||
        widget.voiceController?.phase != ChatVoicePhase.permission) {
      widget.voiceController?.setActive(_active && _visible);
    }
    if (_active) c.refresh(fillGap: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible != _visible) {
      _visible = visible;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.sharedPosts?.setActive(_active && _visible);
        if (mounted) widget.storyReplies?.setActive(_active && _visible);
        if (mounted) {
          media?.setPlaybackActive(_active && _visible);
          widget.voiceController?.setActive(_active && _visible);
        }
      });
    }
  }

  Future<void> _openPost(int messageId) async {
    final post = await widget.sharedPosts?.open(messageId);
    if (!mounted) return;
    if (post == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bài viết không còn khả dụng hoặc chưa thể tải.')));
      return;
    }
    widget.sharedPosts?.setActive(false);
    await Navigator.of(context).pushNamed('/post-detail', arguments: post);
    if (mounted) widget.sharedPosts?.setActive(_active && _visible);
  }

  Future<void> _send() async {
    if (_submitting ||
        c.conversation?.canSend != true ||
        media?.sending == true) {
      return;
    }
    final body = _text.text;
    if (body.runes.length > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tin nhắn tối đa 2.000 ký tự Unicode.')));
      return;
    }
    final queued =
        media?.galleryDrafts.any((d) => d.phase == ChatMediaPhase.selected) ==
            true;
    if (!queued && body.trim().isEmpty) return;
    setState(() => _submitting = true);
    _text.clear();
    try {
      final accepted =
          queued ? await media!.sendQueued(body) : await c.sendText(body);
      if (!accepted && mounted && _text.text.isEmpty) _text.text = body;
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openStory(int messageId) async {
    final args = await widget.storyReplies?.open(messageId);
    if (!mounted) return;
    if (args == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Tin đã hết hạn hoặc không còn khả dụng')));
      return;
    }
    widget.storyReplies?.setActive(false);
    media?.setPlaybackActive(false);
    widget.voiceController?.setActive(false);
    await Navigator.of(context).pushNamed('/story-viewer', arguments: args);
    if (mounted) {
      widget.storyReplies?.setActive(_active && _visible);
      media?.setPlaybackActive(_active && _visible);
      widget.voiceController?.setActive(_active && _visible);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_changed);
    widget.sharedPosts?.dispose();
    widget.storyReplies?.dispose();
    widget.voiceController?.dispose();
    media?.dispose();
    _text.dispose();
    _scroll.dispose();
    _focus.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable: Listenable.merge([
            c,
            if (widget.voiceController != null) widget.voiceController!,
            if (media != null) media!,
            if (widget.sharedPosts != null) widget.sharedPosts!,
            if (widget.storyReplies != null) widget.storyReplies!
          ]),
          builder: (context, _) {
            final peer = c.conversation?.peer;
            final colors = CommunityTheme.of(context);
            return Scaffold(
                backgroundColor: colors.backgroundColor,
                appBar: AppBar(
                    backgroundColor: colors.surfaceColor,
                    leadingWidth: 56,
                    leading: Center(
                        child: Material(
                            color: colors.elevatedSurfaceColor,
                            shape: const CircleBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: IconButton(
                                tooltip: 'Quay lại',
                                constraints: const BoxConstraints(
                                    minWidth: 40, minHeight: 40),
                                padding: EdgeInsets.zero,
                                icon: Icon(CirviaIcons.back,
                                    size: 20, color: colors.textPrimaryColor),
                                onPressed: () =>
                                    Navigator.of(context).maybePop()))),
                    titleSpacing: 4,
                    bottom: PreferredSize(
                        preferredSize: const Size.fromHeight(1),
                        child:
                            Divider(height: 1, color: colors.borderSoftColor)),
                    title: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: peer?.available == true
                            ? () async {
                                await Navigator.of(context).pushNamed(
                                    '/public-profile',
                                    arguments: peer!.id);
                                if (mounted) c.refresh(fillGap: true);
                              }
                            : null,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 4),
                            child: Row(children: [
                              ProfileAvatar(
                                  displayName: peer?.label ?? '',
                                  avatarId: peer?.avatarId,
                                  backgroundColor: colors.primarySoft,
                                  foregroundColor: colors.primaryColor,
                                  radius: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text(peer?.label ?? 'Cuộc trò chuyện',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: colors.textPrimaryColor))),
                            ])))),
                body: SafeArea(
                    top: false,
                    child: Column(children: [
                      if (c.loading) const LinearProgressIndicator(),
                      if (c.error != null)
                        ChatProblem(c.error!, onRetry: c.refresh),
                      if (c.inbox.realtime != null &&
                          !c.inbox.realtimeAvailable)
                        const CirviaConnectionBanner(
                            label:
                                'Chưa kết nối realtime. Tin nhắn vẫn được gửi qua máy chủ.'),
                      Expanded(child: _history()),
                      if (c.readError != null)
                        TextButton(
                            onPressed: c.markRead,
                            child:
                                const Text('Chưa cập nhật đã đọc · Thử lại')),
                      if (c.conversation != null && !c.conversation!.canSend)
                        const Padding(
                            padding: EdgeInsets.all(12),
                            child: Text(
                                'Hiện không thể gửi tin nhắn. Bạn vẫn có thể đọc lịch sử.',
                                textAlign: TextAlign.center)),
                      if (media != null) ChatMediaQueue(controller: media!),
                      if (widget.voiceController != null)
                        ChatVoicePanel(controller: widget.voiceController!),
                      _composer(),
                      if (_showEmoji &&
                          MediaQuery.viewInsetsOf(context).bottom == 0)
                        ChatEmojiPicker(textController: _text),
                    ])));
          }));
  Future<void> _openPeerProfile() async {
    final peer = c.conversation?.peer;
    if (peer?.available != true) return;
    await Navigator.of(context)
        .pushNamed('/public-profile', arguments: peer!.id);
    if (mounted) c.refresh(fillGap: true);
  }

  Widget _buildIntro({required bool isEmpty}) {
    final conversation = c.conversation;
    if (conversation == null) return const SizedBox.shrink();
    final peer = conversation.peer;
    return ConversationIntro(
      displayName: peer.label,
      avatarId: peer.available ? peer.avatarId : null,
      relationshipLabel:
          conversation.canSend && peer.available ? 'Bạn bè trên Cirvia' : null,
      isEmpty: isEmpty,
      onViewProfile: peer.available ? _openPeerProfile : null,
    );
  }

  String _dayLabel(DateTime local) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(local.year, local.month, local.day))
        .inDays;
    if (days == 0) return 'Hôm nay';
    if (days == 1) return 'Hôm qua';
    return DateFormat('dd/MM/yyyy').format(local);
  }

  Widget _history() {
    final messages = c.messages, pending = c.pending.reversed.toList();
    if (messages.isEmpty && pending.isEmpty && !c.loading && c.error == null) {
      return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
              key: const ValueKey('chat-empty-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              child: _buildIntro(isEmpty: true)));
    }
    final shortHistory = !c.hasMore && (messages.length + pending.length) <= 15;
    return Align(
        alignment: Alignment.topCenter,
        child: ListView.builder(
            key: const ValueKey('chat-message-list'),
            controller: _scroll,
            reverse: true,
            shrinkWrap: shortHistory,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: pending.length + messages.length + 1,
            itemBuilder: (context, index) {
              if (index < pending.length) {
                final p = pending[index];
                return Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                        margin: const EdgeInsets.fromLTRB(48, 4, 12, 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: CommunityTheme.of(context).primaryTint,
                            borderRadius: BorderRadius.circular(16)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(p.body),
                              if (p.sending)
                                const Text('Đang gửi...',
                                    style: TextStyle(fontSize: 11))
                              else if (p.error != null)
                                Tooltip(
                                    message: p.error!,
                                    child: TextButton(
                                        onPressed: () => c.retry(p),
                                        child: const Text(
                                            'Gửi thất bại · Thử lại'))),
                            ])));
              }
              final i = index - pending.length;
              if (i == messages.length) {
                return c.hasMore
                    ? Center(
                        child: TextButton(
                            onPressed: c.loadingOlder ? null : c.loadOlder,
                            child: Text(c.loadingOlder
                                ? 'Đang tải...'
                                : 'Tin nhắn cũ hơn')))
                    : _buildIntro(isEmpty: false);
              }
              final message = messages[i], date = message.createdAt.toLocal();
              final older = i + 1 < messages.length
                  ? messages[i + 1].createdAt.toLocal()
                  : null;
              final dayStart = older == null ||
                  date.year != older.year ||
                  date.month != older.month ||
                  date.day != older.day;
              return Column(key: ValueKey('message-${message.id}'), children: [
                if (dayStart)
                  Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      child: Row(children: [
                        Expanded(
                            child: Divider(
                                height: 1,
                                color: CommunityTheme.of(context).borderColor)),
                        Flexible(
                            flex: 0,
                            child: Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: CommunityTheme.of(context)
                                        .elevatedSurfaceColor,
                                    borderRadius: BorderRadius.circular(999)),
                                child: Text(_dayLabel(date),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: CommunityTheme.of(context)
                                            .textSecondaryColor)))),
                        Expanded(
                            child: Divider(
                                height: 1,
                                color: CommunityTheme.of(context).borderColor)),
                      ])),
                ChatMessageBubble(
                    message: message,
                    mine: message.senderId == c.viewerId,
                    read: message.readByRecipient ||
                        message.sequence <= c.peerReadSequence,
                    peerName: c.conversation?.peer.label,
                    peerAvatarId: c.conversation?.peer.available == true
                        ? c.conversation?.peer.avatarId
                        : null,
                    media: message.type == ChatMessageType.sharedPost
                        ? SharedPostCard(
                            preview: widget.sharedPosts?.previews[message.id],
                            loading: widget.sharedPosts?.loading ?? false,
                            opening: widget.sharedPosts?.opening == message.id,
                            error: widget.sharedPosts?.error,
                            onRetry: widget.sharedPosts?.refresh,
                            onOpen: () => _openPost(message.id))
                        : message.type == ChatMessageType.storyReply
                            ? StoryReplyCard(
                                body: message.body ?? '',
                                preview:
                                    widget.storyReplies?.previews[message.id],
                                loading: widget.storyReplies?.loading ?? false,
                                opening:
                                    widget.storyReplies?.opening == message.id,
                                error: widget.storyReplies?.error,
                                onRetry: widget.storyReplies?.refresh,
                                onOpen: () => _openStory(message.id))
                            : message.type == ChatMessageType.audio &&
                                    message.attachment != null &&
                                    media != null
                                ? ChatAudioCard(
                                    media: media!,
                                    attachment: message.attachment!)
                                : message.attachment != null && media != null
                                    ? ChatMediaTile(
                                        message: message, controller: media!)
                                    : null),
              ]);
            }));
  }

  Widget _composer() => ValueListenableBuilder<TextEditingValue>(
      valueListenable: _text,
      builder: (context, value, _) {
        final colors = CommunityTheme.of(context);
        final allowed = c.conversation?.canSend == true;
        final busy = _submitting ||
            media?.sending == true ||
            widget.voiceController?.visible == true;
        final queued = media?.galleryDrafts
                .any((d) => d.phase == ChatMediaPhase.selected) ==
            true;
        final canSend = allowed &&
            !busy &&
            value.text.runes.length <= 2000 &&
            (queued || value.text.trim().isNotEmpty);
        return Container(
            key: const ValueKey('chat-composer'),
            decoration: BoxDecoration(
                color: colors.surfaceColor,
                border: Border(
                    top: BorderSide(
                        color: colors.dark
                            ? colors.borderColor
                            : colors.borderSoftColor))),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (media != null)
                Container(
                    key: const ValueKey('chat-attachment'),
                    width: 44,
                    height: 44,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                        color: colors.elevatedSurfaceColor,
                        shape: BoxShape.circle),
                    child: PopupMenuButton<bool>(
                        tooltip: 'Đính kèm ảnh/video',
                        enabled: allowed && !busy && !media!.picking,
                        padding: EdgeInsets.zero,
                        icon: Icon(CirviaIcons.image,
                            size: 22,
                            color: allowed && !busy && !media!.picking
                                ? colors.primaryColor
                                : colors.textMutedColor),
                        onSelected: (video) {
                          _focus.unfocus();
                          setState(() => _showEmoji = false);
                          media!.pick(video: video);
                        },
                        itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: false,
                                  child:
                                      Text('Ảnh · JPG/PNG/WebP, tối đa 5 MiB')),
                              PopupMenuItem(
                                  value: true,
                                  child: Text(
                                      'Video · MP4, tối đa 50 MiB / 120 giây'))
                            ]))
              else
                Container(
                    width: 44,
                    height: 44,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                        color: colors.elevatedSurfaceColor,
                        shape: BoxShape.circle),
                    child: const IconButton(
                        key: ValueKey('chat-attachment'),
                        tooltip: 'Đính kèm ảnh/video',
                        constraints:
                            BoxConstraints(minWidth: 44, minHeight: 44),
                        padding: EdgeInsets.zero,
                        onPressed: null,
                        icon: Icon(CirviaIcons.image, size: 22))),
              const SizedBox(width: 4),
              Container(
                  width: 44,
                  height: 44,
                  margin: const EdgeInsets.only(bottom: 2),
                  decoration: BoxDecoration(
                      color: colors.elevatedSurfaceColor,
                      shape: BoxShape.circle),
                  child: IconButton(
                      key: const ValueKey('chat-microphone'),
                      tooltip: 'Ghi âm tin nhắn thoại',
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      padding: EdgeInsets.zero,
                      color: colors.primaryColor,
                      onPressed: widget.voiceController?.canRecord == true &&
                              !_submitting
                          ? () {
                              _focus.unfocus();
                              setState(() => _showEmoji = false);
                              widget.voiceController!.begin();
                            }
                          : null,
                      icon: const Icon(CirviaIcons.microphone, size: 21))),
              const SizedBox(width: 6),
              Expanded(
                  child: TextField(
                      key: const ValueKey('chat-message-input'),
                      controller: _text,
                      focusNode: _focus,
                      enabled: allowed,
                      onTap: () {
                        if (_showEmoji) setState(() => _showEmoji = false);
                      },
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                          hintText: 'Nhập tin nhắn...',
                          filled: true,
                          fillColor: colors.elevatedSurfaceColor,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 11),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                  color: colors.primaryColor, width: 1.5)),
                          suffixIconConstraints:
                              const BoxConstraints(minWidth: 44, minHeight: 48),
                          suffixIcon: IconButton(
                              key: const ValueKey('chat-emoji'),
                              tooltip:
                                  _showEmoji ? 'Mở bàn phím' : 'Chọn emoji',
                              onPressed: allowed
                                  ? () {
                                      setState(() => _showEmoji = !_showEmoji);
                                      if (_showEmoji) {
                                        _focus.unfocus();
                                      } else {
                                        _focus.requestFocus();
                                      }
                                    }
                                  : null,
                              color: colors.primaryColor,
                              icon: Icon(
                                  _showEmoji
                                      ? CirviaIcons.keyboard
                                      : CirviaIcons.emoji,
                                  size: 22))))),
              const SizedBox(width: 6),
              Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: IconButton.filled(
                      key: const ValueKey('chat-send'),
                      style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          backgroundColor: CommunityTheme.brandBlue,
                          foregroundColor: CommunityTheme.onBrand,
                          disabledBackgroundColor: colors.elevatedSurfaceColor,
                          disabledForegroundColor: colors.textMutedColor),
                      tooltip: 'Gửi tin nhắn',
                      onPressed: canSend ? _send : null,
                      icon: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: CommunityTheme.onBrand))
                          : const Icon(CirviaIcons.send, size: 20))),
            ]));
      });
}
