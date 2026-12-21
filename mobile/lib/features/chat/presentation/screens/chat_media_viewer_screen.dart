import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/media_stage.dart';
import '../controllers/chat_media_viewer_controller.dart';
import '../widgets/chat_conversation_list.dart';

class ChatMediaViewerScreen extends StatefulWidget {
  final ChatMediaViewerController controller;
  final String sender;
  final DateTime createdAt;
  const ChatMediaViewerScreen(
      {super.key,
      required this.controller,
      required this.sender,
      required this.createdAt});
  @override
  State<ChatMediaViewerScreen> createState() => _ChatMediaViewerScreenState();
}

class _ChatMediaViewerScreenState extends State<ChatMediaViewerScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      widget.controller.pause();
    } else {
      widget.controller.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller, p = c.player;
        return MediaStage(
            child: Scaffold(
                backgroundColor: CommunityTheme.mediaCanvas,
                appBar: AppBar(
                    backgroundColor: CommunityTheme.mediaCanvas,
                    foregroundColor: Colors.white,
                    title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.sender,
                              style: const TextStyle(
                                  fontSize: 16, color: Colors.white)),
                          Text(chatTime(widget.createdAt),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white)),
                        ])),
                body: SafeArea(
                    child: Column(children: [
                  Expanded(
                      child: Center(
                          child: c.loading
                              ? const CircularProgressIndicator(
                                  color: Colors.white)
                              : c.error != null
                                  ? Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(c.error!,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                    color: Colors.white)),
                                            TextButton(
                                                onPressed: c.load,
                                                child: const Text('Thử lại'))
                                          ]))
                                  : c.image != null
                                      ? InteractiveViewer(
                                          minScale: 1,
                                          maxScale: 5,
                                          child: Image.memory(c.image!,
                                              fit: BoxFit.contain))
                                      : p?.value.isInitialized == true
                                          ? AspectRatio(
                                              aspectRatio: p!.value.aspectRatio,
                                              child: VideoPlayer(p))
                                          : const SizedBox.shrink())),
                  if (!c.loading &&
                      c.error == null &&
                      p?.value.isInitialized == true)
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(children: [
                          VideoProgressIndicator(p!,
                              allowScrubbing: true,
                              colors: const VideoProgressColors(
                                  playedColor: CommunityTheme.brandBlue)),
                          Row(children: [
                            IconButton(
                                color: Colors.white,
                                tooltip: p.value.isPlaying
                                    ? 'Tạm dừng'
                                    : 'Phát video',
                                onPressed: () =>
                                    p.value.isPlaying ? p.pause() : p.play(),
                                icon: Icon(p.value.isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow)),
                            Text(
                                '${_duration(p.value.position)} / ${_duration(p.value.duration)}',
                                style: const TextStyle(color: Colors.white)),
                            const Spacer(),
                            IconButton(
                                color: Colors.white,
                                tooltip: 'Bật/tắt âm thanh',
                                onPressed: () =>
                                    p.setVolume(p.value.volume == 0 ? 1 : 0),
                                icon: Icon(p.value.volume == 0
                                    ? Icons.volume_off
                                    : Icons.volume_up))
                          ]),
                        ])),
                ]))));
      });
  String _duration(Duration value) =>
      '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';
}
