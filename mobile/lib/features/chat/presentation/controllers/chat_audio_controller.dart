import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/network/private_media_source.dart';
import '../../domain/models/chat_models.dart';
import 'chat_media_controller.dart';

class ChatAudioController extends ChangeNotifier {
  final ChatMediaController media;
  final ChatAttachment? attachment;
  final File? localFile;
  final VideoPlayerController Function(File)? localPlayerFactory;
  final VideoPlayerController Function(PrivateMediaSource)? remotePlayerFactory;
  late final int _session;
  VideoPlayerController? player;
  bool loading = false, _disposed = false;
  String? error;
  int _generation = 0;
  ChatAudioController(this.media,
      {this.attachment,
      this.localFile,
      this.localPlayerFactory,
      this.remotePlayerFactory})
      : assert((attachment == null) != (localFile == null)) {
    _session = media.conversation.inbox.sessionEpoch;
    media.registerAudio(pause);
    media.addListener(_visibility);
    media.conversation.inbox.addSessionEndListener(clear);
  }
  bool _current(int generation) =>
      !_disposed &&
      generation == _generation &&
      media.playbackActive &&
      _session == media.conversation.inbox.sessionEpoch &&
      media.conversation.inbox.userId != null;
  bool get playing => player?.value.isPlaying == true;
  Duration get position => player?.value.position ?? Duration.zero;
  Duration get duration =>
      player?.value.duration ??
      Duration(milliseconds: attachment?.durationMs ?? 0);
  Future<void> toggle() async {
    if (loading || !_current(_generation)) return;
    if (playing) {
      await pause();
      return;
    }
    final generation = ++_generation;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await media.pauseAudio(except: pause);
      if (attachment != null) {
        final status = await media.repository
            .metadata(media.conversation.id, attachment!.id);
        if (status.attachment?.id != attachment!.id ||
            status.attachment?.type != ChatMessageType.audio ||
            !['READY', 'ATTACHED'].contains(status.status)) {
          throw const ChatMediaValidation('Tin nhắn thoại không còn khả dụng.');
        }
      }
      if (!_current(generation)) return;
      if (player == null) {
        final VideoPlayerController next;
        if (localFile != null) {
          if (!await localFile!.exists()) {
            throw const ChatMediaValidation('Bản ghi đã bị xóa.');
          }
          next = localPlayerFactory?.call(localFile!) ??
              VideoPlayerController.file(localFile!);
        } else {
          final source =
              media.repository.audio(media.conversation.id, attachment!);
          next = remotePlayerFactory?.call(source) ??
              VideoPlayerController.networkUrl(source.uri,
                  httpHeaders: source.headers);
        }
        player = next;
        await next.initialize().timeout(const Duration(seconds: 25));
        if (!_current(generation)) {
          if (player == next) player = null;
          await next.dispose();
          return;
        }
        if (next.value.duration.inMilliseconds < 1 ||
            next.value.duration.inMilliseconds > 120000) {
          throw const ChatMediaValidation(
              'Thời lượng tin nhắn thoại không hợp lệ.');
        }
        next.addListener(_changed);
      }
      if (!_current(generation)) return;
      if (position >= duration) await player!.seekTo(Duration.zero);
      await player!.play();
      if (!_current(generation)) await player?.pause();
    } catch (_) {
      if (!_disposed && generation == _generation) {
        final old = player;
        player = null;
        old?.removeListener(_changed);
        await old?.dispose();
        error =
            'Không thể phát tin nhắn thoại. Kiểm tra kết nối hoặc quyền truy cập rồi thử lại.';
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> pause() async {
    await player?.pause();
  }

  Future<void> seek(double milliseconds) async {
    if (!_current(_generation) || player?.value.isInitialized != true) return;
    await player!.seekTo(Duration(
        milliseconds: milliseconds.clamp(0, duration.inMilliseconds).round()));
  }

  void _changed() {
    if (_disposed) return;
    if (player?.value.hasError == true && error == null) {
      error = 'Âm thanh không còn khả dụng. Vui lòng thử lại.';
      unawaited(pause());
    }
    notifyListeners();
  }

  void _visibility() {
    if (!media.playbackActive) {
      _generation++;
      loading = false;
      if (player?.value.isInitialized != true) {
        final old = player;
        player = null;
        old?.removeListener(_changed);
        unawaited(old?.dispose());
      } else {
        unawaited(pause());
      }
    }
    if (!_disposed) notifyListeners();
  }

  void clear() {
    _generation++;
    loading = false;
    final old = player;
    player = null;
    old?.removeListener(_changed);
    unawaited(old?.dispose());
    error = 'Phiên đăng nhập đã thay đổi.';
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    media.unregisterAudio(pause);
    media.removeListener(_visibility);
    media.conversation.inbox.removeSessionEndListener(clear);
    clear();
    super.dispose();
  }
}
