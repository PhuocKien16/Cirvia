import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import '../../domain/models/chat_models.dart';
import 'chat_media_controller.dart';

class ChatMediaViewerController extends ChangeNotifier {
  final ChatMediaController media;
  final ChatAttachment attachment;
  Uint8List? image;
  VideoPlayerController? player;
  bool loading = false, _disposed = false;
  String? error;
  int _epoch = 0;
  ChatMediaViewerController(this.media, this.attachment) {
    media.conversation.inbox.addSessionEndListener(clear);
  }
  Future<void> load() async {
    if (loading || _disposed || media.conversation.inbox.userId == null) return;
    final epoch = ++_epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (attachment.type == ChatMessageType.image) {
        final bytes = await media.image(attachment);
        if (_disposed || epoch != _epoch) return;
        image = bytes;
      } else {
        await media.repository.metadata(media.conversation.id, attachment.id);
        if (_disposed || epoch != _epoch) return;
        final source =
            media.repository.video(media.conversation.id, attachment);
        final next = VideoPlayerController.networkUrl(source.uri,
            httpHeaders: source.headers);
        final previous = player;
        player = next;
        await previous?.dispose();
        await next.initialize().timeout(const Duration(seconds: 25));
        if (_disposed || epoch != _epoch) {
          await next.dispose();
          return;
        }
        next.addListener(_changed);
      }
    } catch (_) {
      if (!_disposed && epoch == _epoch) {
        error =
            'Không thể mở media. Tệp có thể không còn khả dụng hoặc quyền truy cập đã thay đổi.';
      }
    } finally {
      if (!_disposed && epoch == _epoch) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _changed() {
    if (_disposed) return;
    if (player?.value.hasError == true) {
      error = 'Không thể phát video. Hãy kiểm tra kết nối và thử lại.';
    }
    notifyListeners();
  }

  void pause() {
    unawaited(player?.pause());
  }

  void clear() {
    _epoch++;
    image = null;
    loading = false;
    error = 'Phiên đăng nhập đã thay đổi.';
    final previous = player;
    player = null;
    previous?.removeListener(_changed);
    unawaited(previous?.dispose());
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    media.conversation.inbox.removeSessionEndListener(clear);
    super.dispose();
  }
}
