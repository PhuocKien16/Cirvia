import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../controllers/story_composer_controller.dart';

class StoryComposerScreen extends StatefulWidget {
  final StoryComposerController controller;
  const StoryComposerScreen({super.key, required this.controller});
  @override
  State<StoryComposerScreen> createState() => _StoryComposerScreenState();
}

class _StoryComposerScreenState extends State<StoryComposerScreen>
    with WidgetsBindingObserver {
  final _caption = TextEditingController();
  StoryComposerController get c => widget.controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    c.setActive(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _caption.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final colors = CommunityTheme.of(context), draft = c.draft;
            return PopScope(
                canPop: !c.committing,
                child: Scaffold(
                    appBar: AppBar(title: const Text('Tạo tin'), actions: [
                      TextButton(
                          onPressed: draft != null &&
                                  !c.sending &&
                                  !c.picking &&
                                  _caption.text.runes.length <= 500
                              ? () async {
                                  final sent = await c.publish(_caption.text);
                                  if (sent && context.mounted) {
                                    Navigator.of(context).pop(true);
                                  }
                                }
                              : null,
                          child: Text(c.committing ? 'Đang đăng...' : 'Đăng')),
                    ]),
                    body: SafeArea(
                        child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                          Text(
                              'Tin hiển thị 24 giờ với bạn bè. Ảnh tối đa 5 MiB; video MP4 tối đa 15 giây/10 MiB.',
                              style:
                                  TextStyle(color: colors.textSecondaryColor)),
                          const SizedBox(height: 12),
                          if (draft != null)
                            ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: AspectRatio(
                                    aspectRatio: 4 / 5,
                                    child: draft.video && c.video != null
                                        ? Stack(
                                            alignment: Alignment.center,
                                            children: [
                                                VideoPlayer(c.video!),
                                                IconButton.filled(
                                                    tooltip:
                                                        'Phát hoặc tạm dừng xem trước',
                                                    onPressed: () {
                                                      c.video!.value.isPlaying
                                                          ? c.video!.pause()
                                                          : c.video!.play();
                                                      setState(() {});
                                                    },
                                                    icon: Icon(
                                                        c.video!.value.isPlaying
                                                            ? Icons.pause
                                                            : Icons.play_arrow))
                                              ])
                                        : Image.file(draft.file,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Center(
                                                    child: Text(
                                                        'Chưa xem trước được ảnh.'))))),
                          if (c.error != null)
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Text(c.error!,
                                    style: TextStyle(
                                        color: colors.destructiveColor))),
                          if (c.sending)
                            LinearProgressIndicator(
                                value: c.committing ? null : c.progress),
                          const SizedBox(height: 12),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            OutlinedButton.icon(
                                onPressed: c.sending || c.picking
                                    ? null
                                    : () => c.pick(video: false),
                                icon: const Icon(Icons.photo_outlined),
                                label: const Text('Chọn ảnh')),
                            OutlinedButton.icon(
                                onPressed: c.sending || c.picking
                                    ? null
                                    : () => c.pick(video: true),
                                icon: const Icon(Icons.videocam_outlined),
                                label: const Text('Chọn video')),
                            OutlinedButton.icon(
                                onPressed: c.sending || c.picking
                                    ? null
                                    : () => c.pick(video: false, camera: true),
                                icon: const Icon(Icons.camera_alt_outlined),
                                label: const Text('Chụp ảnh')),
                            if (draft != null && !draft.video)
                              OutlinedButton.icon(
                                  onPressed:
                                      c.sending || c.picking ? null : c.crop,
                                  icon: const Icon(Icons.crop),
                                  label: const Text('Cắt ảnh 4:5')),
                          ]),
                          if (c.picking)
                            const Padding(
                                padding: EdgeInsets.all(12),
                                child:
                                    Center(child: CircularProgressIndicator())),
                          const SizedBox(height: 12),
                          TextField(
                              controller: _caption,
                              enabled: !c.sending,
                              minLines: 1,
                              maxLines: 4,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                  labelText: 'Chú thích (không bắt buộc)',
                                  counterText:
                                      '${_caption.text.runes.length}/500')),
                          if (c.sending && !c.committing)
                            TextButton(
                                onPressed: c.cancel,
                                child: const Text('Hủy tải lên')),
                        ]))));
          }));
}
