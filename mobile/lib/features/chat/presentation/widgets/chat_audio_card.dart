import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/models/chat_models.dart';
import '../controllers/chat_audio_controller.dart';
import '../controllers/chat_media_controller.dart';

String voiceTime(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

class ChatAudioCard extends StatefulWidget {
  final ChatMediaController media;
  final ChatAttachment attachment;
  const ChatAudioCard(
      {super.key, required this.media, required this.attachment});
  @override
  State<ChatAudioCard> createState() => _ChatAudioCardState();
}

class _ChatAudioCardState extends State<ChatAudioCard> {
  late ChatAudioController _audio;
  @override
  void initState() {
    super.initState();
    _audio = ChatAudioController(widget.media, attachment: widget.attachment);
  }

  @override
  void didUpdateWidget(covariant ChatAudioCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media != widget.media ||
        oldWidget.attachment.id != widget.attachment.id) {
      _audio.dispose();
      _audio = ChatAudioController(widget.media, attachment: widget.attachment);
    }
  }

  @override
  void dispose() {
    _audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
      key: const ValueKey('chat-audio-card'),
      width: 260,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: CommunityTheme.of(context).surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CommunityTheme.of(context).borderColor)),
      child: ChatAudioControls(
          controller: _audio, durationMs: widget.attachment.durationMs ?? 0));
}

class ChatAudioControls extends StatelessWidget {
  final ChatAudioController controller;
  final int durationMs;
  const ChatAudioControls(
      {super.key, required this.controller, required this.durationMs});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final colors = CommunityTheme.of(context);
        final maximum = controller.duration.inMilliseconds > 0
            ? controller.duration.inMilliseconds
            : durationMs;
        final position = controller.position.inMilliseconds
            .clamp(0, maximum > 0 ? maximum : 0);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(
                tooltip: controller.playing
                    ? 'Tạm dừng tin nhắn thoại'
                    : 'Phát tin nhắn thoại',
                onPressed:
                    controller.loading || !controller.media.playbackActive
                        ? null
                        : controller.toggle,
                color: colors.primaryColor,
                icon: controller.loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(controller.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded)),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Tin nhắn thoại',
                      style: TextStyle(color: colors.textPrimaryColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text('${voiceTime(position)} / ${voiceTime(maximum)}',
                      style: TextStyle(
                          fontSize: 12, color: colors.textSecondaryColor)),
                ])),
          ]),
          Slider(
              value: position.toDouble(),
              max: maximum > 0 ? maximum.toDouble() : 1,
              semanticFormatterCallback: (value) => voiceTime(value.toInt()),
              onChanged: controller.player?.value.isInitialized == true
                  ? controller.seek
                  : null),
          if (controller.error != null) ...[
            Text(controller.error!,
                style: TextStyle(fontSize: 12, color: colors.destructiveColor)),
            TextButton(
                onPressed: controller.loading ? null : controller.toggle,
                child: const Text('Thử lại')),
          ],
        ]);
      });
}
