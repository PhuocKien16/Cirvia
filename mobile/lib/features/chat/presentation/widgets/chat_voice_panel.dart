import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/repositories/voice_recorder.dart';
import '../controllers/chat_voice_controller.dart';
import '../controllers/chat_media_controller.dart';
import 'chat_audio_card.dart';

class ChatVoicePanel extends StatelessWidget {
  final ChatVoiceController controller;
  const ChatVoicePanel({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller, colors = CommunityTheme.of(context);
        if (!c.visible) return const SizedBox.shrink();
        final title = switch (c.phase) {
          ChatVoicePhase.permission => 'Đang chờ quyền micro…',
          ChatVoicePhase.recording =>
            'Đang ghi âm · ${voiceTime(c.elapsed.inMilliseconds)}',
          ChatVoicePhase.stopping => 'Đang xử lý bản ghi…',
          ChatVoicePhase.sending => 'Đang gửi tin nhắn thoại…',
          _ => 'Nghe lại tin nhắn thoại',
        };
        return Container(
            key: const ValueKey('chat-voice-panel'),
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: colors.surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.borderColor)),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimaryColor)),
                  if (c.phase == ChatVoicePhase.recording)
                    Text('Tối đa 2 phút. Nhấn Dừng để nghe lại trước khi gửi.',
                        style: TextStyle(
                            fontSize: 12, color: colors.textSecondaryColor)),
                  if (c.phase == ChatVoicePhase.permission ||
                      c.phase == ChatVoicePhase.stopping)
                    const LinearProgressIndicator(),
                  if (c.phase == ChatVoicePhase.sending)
                    LinearProgressIndicator(value: c.draft?.progress),
                  if (c.previewPlayer != null && c.clip != null)
                    ChatAudioControls(
                        controller: c.previewPlayer!,
                        durationMs: c.clip!.durationMs),
                  if (c.error != null)
                    Text(c.error!,
                        style: TextStyle(color: colors.destructiveColor)),
                  Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                    TextButton(
                        onPressed: c.draft?.phase == ChatMediaPhase.sending
                            ? null
                            : c.cancel,
                        child: const Text('Hủy')),
                    if (c.phase == ChatVoicePhase.recording)
                      FilledButton(
                          onPressed: c.stop, child: const Text('Dừng ghi âm')),
                    if (c.canRecord && c.phase == ChatVoicePhase.failed)
                      TextButton(
                          onPressed: c.begin, child: const Text('Thử lại')),
                    if (c.permission == VoicePermission.permanentlyDenied)
                      TextButton(
                          onPressed: c.recorder.openSettings,
                          child: const Text('Mở Cài đặt')),
                    if (c.clip != null)
                      FilledButton.icon(
                          onPressed: c.canSend ? c.send : null,
                          icon: const Icon(Icons.send_rounded),
                          label: const Text('Gửi bản ghi')),
                  ]),
                ]));
      });
}
