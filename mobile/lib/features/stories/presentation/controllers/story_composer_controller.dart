import 'dart:async';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../../chat/presentation/controllers/chat_conversation_controller.dart';
import '../../domain/story_models.dart';
import '../../domain/story_repository.dart';
import 'stories_controller.dart';

class StoryComposerController extends ChangeNotifier {
  final StoriesController stories;
  final StoryPicker picker;
  late final int _session;
  StoryDraft? draft;
  VideoPlayerController? video;
  bool picking = false, sending = false, committing = false, _disposed = false;
  double progress = 0;
  String? error, _sha, _caption;
  String _uploadKey = newChatId(), _publishKey = newChatId();
  int? _uploadId;
  int _generation = 0;
  Completer<void> _cancel = Completer<void>();
  bool get current =>
      !_disposed && stories.userId != null && _session == stories.epoch;
  StoryComposerController(this.stories, this.picker) {
    _session = stories.epoch;
    stories.addListener(_sessionChanged);
  }
  void _sessionChanged() {
    if (!current) {
      cancel();
    }
  }

  Future<void> pick({required bool video, bool camera = false}) async {
    if (!current || picking || sending) return;
    final generation = ++_generation;
    picking = true;
    error = null;
    notifyListeners();
    StoryDraft? chosen;
    try {
      chosen = await picker.pick(video: video, camera: camera);
      if (!current || generation != _generation) {
        if (chosen != null) await picker.discard(chosen);
        return;
      }
      if (chosen == null) return;
      await _replace(chosen);
    } catch (failure) {
      if (current && generation == _generation) {
        error = failure is PlatformException &&
                (failure.code.contains('denied') ||
                    failure.code.contains('restricted'))
            ? 'Chưa có quyền truy cập thư viện hoặc camera. Vui lòng cấp quyền trong Cài đặt Android.'
            : 'Chưa chọn được media. Ảnh tối đa 5 MiB; video MP4 tối đa 15 giây/10 MiB.';
      }
    } finally {
      if (current && generation == _generation) {
        picking = false;
        notifyListeners();
      }
    }
  }

  Future<void> _replace(StoryDraft next) async {
    final generation = _generation;
    final old = draft;
    draft = null;
    final oldVideo = video;
    video = null;
    await oldVideo?.dispose();
    if (old != null && old != next) await picker.discard(old);
    if (!current || generation != _generation) {
      await picker.discard(next);
      return;
    }
    if (next.video) {
      final player = VideoPlayerController.file(next.file);
      try {
        await player.initialize();
        if (!current ||
            generation != _generation ||
            player.value.duration > const Duration(seconds: 15) ||
            player.value.duration <= Duration.zero ||
            player.value.size.longestSide > 1920 ||
            player.value.size.shortestSide > 1080) {
          throw const FormatException('Video limit');
        }
        video = player;
      } catch (_) {
        await player.dispose();
        await picker.discard(next);
        rethrow;
      }
    }
    if (!current || generation != _generation) {
      await picker.discard(next);
      return;
    }
    draft = next;
    _sha = _caption = null;
    _uploadId = null;
    _uploadKey = newChatId();
    _publishKey = newChatId();
    progress = 0;
  }

  Future<void> crop() async {
    final selected = draft;
    if (!current || selected == null || selected.video || sending || picking) {
      return;
    }
    final generation = _generation;
    picking = true;
    error = null;
    notifyListeners();
    try {
      final cropped = await picker.crop(selected);
      if (!current || generation != _generation) {
        await picker.discard(cropped);
        return;
      }
      await _replace(cropped);
    } catch (_) {
      if (current) error = 'Chưa cắt được ảnh. Vui lòng chọn ảnh khác.';
    } finally {
      if (current) {
        picking = false;
        notifyListeners();
      }
    }
  }

  Future<bool> publish(String caption) async {
    final selected = draft;
    if (!current ||
        selected == null ||
        sending ||
        picking ||
        caption.runes.length > 500) {
      return false;
    }
    final generation = _generation;
    sending = true;
    error = null;
    _cancel = Completer<void>();
    notifyListeners();
    try {
      if (_caption != caption) {
        _publishKey = newChatId();
        _caption = caption;
      }
      _sha ??= (await sha256.bind(selected.file.openRead()).first).toString();
      if (!current || generation != _generation) return false;
      final reserved = _uploadId == null
          ? await stories.repository.reserve(selected, _uploadKey)
          : StoryUpload(_uploadId!, 'PENDING');
      if (!current || generation != _generation) return false;
      _uploadId = reserved.id;
      final ready = await stories.repository
          .upload(reserved.id, selected, _sha!, _cancel.future, (sent, total) {
        if (current && generation == _generation) {
          progress = total == 0 ? 0 : sent / total;
          notifyListeners();
        }
      });
      if (!current || generation != _generation) return false;
      if (ready.id != reserved.id ||
          !['READY', 'ATTACHED'].contains(ready.status)) {
        throw const FormatException('Upload not ready');
      }
      committing = true;
      notifyListeners();
      final result = await stories.repository.publish(
          ready.id, _publishKey, caption.trim().isEmpty ? null : caption);
      if (!current ||
          generation != _generation ||
          result.author.userId != stories.userId) {
        return false;
      }
      draft = null;
      await video?.dispose();
      video = null;
      await picker.discard(selected);
      unawaited(stories.load());
      return true;
    } catch (_) {
      if (current && generation == _generation) {
        error = 'Chưa đăng được tin. Kiểm tra giới hạn media/quota và thử lại.';
      }
      return false;
    } finally {
      if (current && generation == _generation) {
        sending = committing = false;
        notifyListeners();
      }
    }
  }

  void setActive(bool active) {
    if (!active) unawaited(video?.pause());
  }

  void cancel() {
    _generation++;
    if (!_cancel.isCompleted) _cancel.complete();
    final selected = draft;
    draft = null;
    final player = video;
    video = null;
    unawaited(player?.dispose());
    if (selected != null) unawaited(picker.discard(selected));
    sending = committing = picking = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stories.removeListener(_sessionChanged);
    cancel();
    super.dispose();
  }
}
