import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/voice_recorder.dart';
import 'chat_audio_controller.dart';
import 'chat_media_controller.dart';

enum ChatVoicePhase {
  idle,
  permission,
  recording,
  stopping,
  preview,
  sending,
  failed
}

class ChatVoiceController extends ChangeNotifier {
  final ChatMediaController media;
  final VoiceRecorder recorder;
  final ChatAudioController Function(File)? previewFactory;
  late final int _session;
  late final StreamSubscription<VoiceClip> _completed;
  Timer? _timer;
  final _clock = Stopwatch();
  bool _disposed = false, _active = true;
  int _generation = 0;
  File? _started;
  VoiceClip? clip;
  ChatMediaDraft? draft;
  ChatAudioController? previewPlayer;
  ChatVoicePhase phase = ChatVoicePhase.idle;
  VoicePermission? permission;
  String? error;
  Duration get elapsed => _clock.elapsed;
  bool get visible => phase != ChatVoicePhase.idle;
  bool get busy => [
        ChatVoicePhase.permission,
        ChatVoicePhase.stopping,
        ChatVoicePhase.sending
      ].contains(phase);
  bool get canRecord =>
      _current(_generation) &&
      _active &&
      media.conversation.conversation?.canSend == true &&
      !media.sending &&
      !media.picking &&
      media.galleryDrafts.isEmpty &&
      (phase == ChatVoicePhase.idle ||
          (phase == ChatVoicePhase.failed && clip == null));
  bool get canSend =>
      _current(_generation) &&
      _active &&
      media.conversation.conversation?.canSend == true &&
      clip != null &&
      [ChatVoicePhase.preview, ChatVoicePhase.failed].contains(phase);
  ChatVoiceController(this.media, this.recorder, {this.previewFactory}) {
    _session = media.conversation.inbox.sessionEpoch;
    media.conversation.inbox.addSessionEndListener(clear);
    media.addListener(_changed);
    media.conversation.addListener(_changed);
    _completed = recorder.completed.listen((value) {
      if (phase == ChatVoicePhase.recording) {
        unawaited(_accept(value, _generation));
      }
    }, onError: (Object _) {
      if ([ChatVoicePhase.recording, ChatVoicePhase.stopping].contains(phase)) {
        unawaited(_failed('Không thể ghi âm. Vui lòng thử lại.'));
      }
    });
  }
  bool _current(int generation) =>
      !_disposed &&
      generation == _generation &&
      _session == media.conversation.inbox.sessionEpoch &&
      media.conversation.inbox.userId != null;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _changed() {
    if (_disposed) return;
    if (media.conversation.conversation?.canSend != true &&
        [
          ChatVoicePhase.permission,
          ChatVoicePhase.recording,
          ChatVoicePhase.stopping
        ].contains(phase)) {
      unawaited(cancel());
    }
    _notify();
  }

  Future<void> begin() async {
    if (!canRecord) return;
    final generation = ++_generation;
    error = null;
    phase = ChatVoicePhase.permission;
    _notify();
    try {
      await media.pauseAudio();
      permission = await recorder.requestPermission();
      if (!_current(generation) || !_active) return;
      if (permission != VoicePermission.granted) {
        error = permission == VoicePermission.permanentlyDenied
            ? 'Quyền micro đã bị tắt. Mở Cài đặt để cho phép ghi âm.'
            : 'Cần quyền micro để ghi âm tin nhắn. Bạn có thể thử lại.';
        phase = ChatVoicePhase.failed;
        _notify();
        return;
      }
      final file = await recorder.start();
      if (!_current(generation) || !_active) {
        await recorder.cancel();
        return;
      }
      _started = file;
      phase = ChatVoicePhase.recording;
      _clock.reset();
      _clock.start();
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_clock.elapsed >= const Duration(seconds: 119)) {
          unawaited(stop());
        } else {
          _notify();
        }
      });
      _notify();
    } catch (e) {
      if (_current(generation)) {
        await _failed(e is VoiceCaptureFailure
            ? e.message
            : 'Không thể bắt đầu ghi âm. Vui lòng thử lại.');
      }
    }
  }

  void _stopClock() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  Future<void> stop() async {
    if (phase != ChatVoicePhase.recording) return;
    final generation = _generation;
    phase = ChatVoicePhase.stopping;
    _stopClock();
    _notify();
    try {
      await _accept(await recorder.stop(), generation);
    } catch (_) {
      if (_current(generation)) {
        await _failed('Bản ghi chưa sẵn sàng. Vui lòng ghi lại.');
      }
    }
  }

  Future<void> _accept(VoiceClip value, int generation) async {
    _stopClock();
    if (!_current(generation) || !_active) {
      await _delete(value.file);
      return;
    }
    phase = ChatVoicePhase.stopping;
    _notify();
    try {
      if (value.durationMs < 1 ||
          value.durationMs > 120000 ||
          value.sizeBytes < 1 ||
          value.sizeBytes > 10485760 ||
          !await value.file.exists() ||
          await value.file.length() != value.sizeBytes) {
        throw const VoiceCaptureFailure(
            'Bản ghi không hợp lệ hoặc vượt 120 giây / 10 MiB.');
      }
      if (!_current(generation) || !_active) {
        await _delete(value.file);
        return;
      }
      clip = value;
      _started = value.file;
      draft = ChatMediaDraft(
          value.file, ChatMessageType.audio, 'audio/mp4', value.sizeBytes);
      previewPlayer?.dispose();
      previewPlayer = previewFactory?.call(value.file) ??
          ChatAudioController(media, localFile: value.file);
      phase = ChatVoicePhase.preview;
      error = null;
      _notify();
    } catch (e) {
      await _delete(value.file);
      if (_current(generation)) {
        await _failed(e is VoiceCaptureFailure
            ? e.message
            : 'Không thể đọc bản ghi. Vui lòng ghi lại.');
      }
    }
  }

  Future<void> send() async {
    if (!canSend || draft == null) return;
    final generation = _generation, sending = draft!;
    phase = ChatVoicePhase.sending;
    error = null;
    previewPlayer?.dispose();
    previewPlayer = null;
    _notify();
    final success = await media.sendVoice(sending);
    if (!_current(generation)) return;
    if (success) {
      await _release();
      if (_current(generation)) {
        phase = ChatVoicePhase.idle;
        _notify();
      }
    } else {
      phase = ChatVoicePhase.failed;
      error = sending.error ??
          'Chưa xác nhận gửi tin nhắn thoại. Vui lòng thử lại.';
      if (clip != null) {
        previewPlayer = previewFactory?.call(clip!.file) ??
            ChatAudioController(media, localFile: clip!.file);
      }
      _notify();
    }
  }

  Future<void> _delete(File file) async {
    try {
      await recorder.delete(file);
    } catch (_) {
      /* Native private-cache cleanup retries on a later cancel/start. */
    }
  }

  Future<void> _release() async {
    _stopClock();
    previewPlayer?.dispose();
    previewPlayer = null;
    final file = clip?.file ?? _started;
    clip = null;
    _started = null;
    draft = null;
    try {
      await recorder.cancel();
    } catch (_) {}
    if (file != null) await _delete(file);
  }

  Future<void> _failed(String message) async {
    final generation = ++_generation;
    await _release();
    if (!_current(generation)) return;
    phase = ChatVoicePhase.failed;
    error = message;
    _notify();
  }

  Future<void> cancel() async {
    if (draft?.phase == ChatMediaPhase.sending) return;
    ++_generation;
    if (draft != null) media.cancel(draft!);
    phase = ChatVoicePhase.idle;
    error = null;
    await _release();
    _notify();
  }

  void setActive(bool active) {
    _active = active;
    if (!active) {
      unawaited(previewPlayer?.pause());
      if ([
        ChatVoicePhase.permission,
        ChatVoicePhase.recording,
        ChatVoicePhase.stopping
      ].contains(phase)) {
        unawaited(cancel());
      }
    }
    _notify();
  }

  void clear() {
    ++_generation;
    phase = ChatVoicePhase.idle;
    error = null;
    unawaited(_release());
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    _completed.cancel();
    media.removeListener(_changed);
    media.conversation.removeListener(_changed);
    media.conversation.inbox.removeSessionEndListener(clear);
    unawaited(_release());
    super.dispose();
  }
}
