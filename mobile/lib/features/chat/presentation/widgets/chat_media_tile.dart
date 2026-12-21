import 'package:flutter/material.dart';
import 'dart:typed_data';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/models/chat_models.dart';
import '../controllers/chat_media_controller.dart';
import '../controllers/chat_media_viewer_controller.dart';
import '../screens/chat_media_viewer_screen.dart';

class ChatMediaTile extends StatefulWidget {
  final ChatMessage message;
  final ChatMediaController controller;
  const ChatMediaTile(
      {super.key, required this.message, required this.controller});
  @override
  State<ChatMediaTile> createState() => _ChatMediaTileState();
}

class _ChatMediaTileState extends State<ChatMediaTile> {
  Future<Uint8List>? _image;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (widget.message.attachment?.type == ChatMessageType.image) {
      _image = widget.controller.image(widget.message.attachment!);
      // Retry can fail before the next frame attaches FutureBuilder. Keep the
      // original future (and its error state), while handling that timing gap.
      _image!.ignore();
    }
  }

  @override
  void didUpdateWidget(covariant ChatMediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.message.attachment?.id != widget.message.attachment?.id ||
        oldWidget.message.attachment?.contentPath !=
            widget.message.attachment?.contentPath) {
      _image = null;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.message.attachment!;
    return Semantics(
        label: a.type == ChatMessageType.image ? 'Xem ảnh' : 'Phát video',
        button: true,
        child: InkWell(
            onTap: () {
              final viewer = ChatMediaViewerController(widget.controller, a);
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChatMediaViewerScreen(
                      controller: viewer,
                      sender: widget.message.senderId ==
                              widget.controller.conversation.viewerId
                          ? 'Bạn'
                          : widget.controller.conversation.conversation?.peer
                                  .label ??
                              'Người dùng',
                      createdAt: widget.message.createdAt)));
            },
            child: LayoutBuilder(
                builder: (context, constraints) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                        width: constraints.maxWidth.clamp(0, 260).toDouble(),
                        child: AspectRatio(
                            aspectRatio:
                                (a.width ?? 0) > 0 && (a.height ?? 0) > 0
                                    ? (a.width! / a.height!).clamp(.85, 1.8)
                                    : 1.5,
                            child: ColoredBox(
                                color: CommunityTheme.of(context)
                                    .receivedMessageColor,
                                child: a.type == ChatMessageType.image
                                    ? FutureBuilder<Uint8List>(
                                        future: _image,
                                        builder: (context, snap) {
                                          if (snap.hasData) {
                                            return Image.memory(snap.data!,
                                                fit: BoxFit.cover,
                                                cacheWidth: 660,
                                                errorBuilder: (_, __, ___) =>
                                                    _imageError());
                                          }
                                          if (snap.hasError) {
                                            return _imageError();
                                          }
                                          return const Center(
                                              child:
                                                  CircularProgressIndicator());
                                        })
                                    : _videoPreview(a))))))));
  }

  Widget _imageError() => Center(
      child: TextButton.icon(
          onPressed: () => setState(_load),
          icon: const Icon(Icons.broken_image_outlined),
          label: const Text('Ảnh không khả dụng · Thử lại',
              textAlign: TextAlign.center)));

  // The current attachment contract has no thumbnail. This is a media placeholder,
  // never a fabricated frame or an unauthenticated request for the video bytes.
  Widget _videoPreview(ChatAttachment attachment) => DecoratedBox(
      key: const ValueKey('chat-video-placeholder'),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
            CommunityTheme.of(context).receivedMessageColor,
            CommunityTheme.of(context).borderColor
          ])),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
            top: 16,
            left: 16,
            child: Icon(Icons.videocam_outlined,
                size: 28,
                color: CommunityTheme.of(context).textSecondaryColor)),
        Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
                color: CommunityTheme.brandBlue, shape: BoxShape.circle),
            child: const Icon(Icons.play_arrow_rounded,
                color: Colors.white, size: 34)),
        Positioned(
            bottom: 12,
            left: 14,
            right: 14,
            child: Row(children: [
              Expanded(
                  child: Text('Video',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: CommunityTheme.of(context).textPrimaryColor))),
              if (attachment.durationMs != null && attachment.durationMs! > 0)
                Text(_duration(attachment.durationMs!),
                    style: TextStyle(
                        fontSize: 12,
                        color: CommunityTheme.of(context).textSecondaryColor)),
            ])),
      ]));

  String _duration(int milliseconds) {
    final seconds = (milliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
