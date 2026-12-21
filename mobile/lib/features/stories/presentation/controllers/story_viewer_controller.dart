import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/private_media_source.dart';
import '../../../chat/domain/models/chat_models.dart';
import '../../../chat/presentation/controllers/chat_conversation_controller.dart';
import '../../domain/story_models.dart';
import 'stories_controller.dart';

typedef StoryVideoFactory = VideoPlayerController Function(
    PrivateMediaSource source);

class StoryViewerController extends ChangeNotifier {
  final StoriesController stories;
  final StoryViewerArgs args;
  final Future<void> Function(ChatMessage)? onMessage;
  final StoryVideoFactory _videoFactory;
  final Stopwatch _watch = Stopwatch()..start();
  late final Duration Function() _elapsed;
  late final int _session;
  StoryDetail? detail;
  Uint8List? image;
  VideoPlayerController? video;
  bool loading = false,
      sending = false,
      deleting = false,
      unavailable = false,
      completed = false;
  bool _disposed = false, _active = true, _paused = false, _verifying = false;
  int index = 0, _generation = 0;
  String? error, _replyKey, _replyBody;
  int? sentConversation;
  double progress = 0;
  Duration _deadline = Duration.zero, _lastTick = Duration.zero;
  Timer? _tick, _expiry, _revalidate;
  bool get current =>
      !_disposed && _session == stories.epoch && stories.userId != null;
  bool get available =>
      current &&
      _active &&
      !unavailable &&
      !loading &&
      detail != null &&
      _elapsed() < _deadline &&
      (image != null || video?.value.isInitialized == true);
  bool get own => detail?.author.userId == stories.userId;
  List<double> get segments => List.generate(
      args.ids.length,
      (i) => i < index
          ? 1
          : i == index
              ? progress
              : 0);
  StoryViewerController(this.stories, this.args,
      {this.onMessage,
      StoryVideoFactory? videoFactory,
      Duration Function()? elapsed})
      : _videoFactory = videoFactory ??
            ((source) => VideoPlayerController.networkUrl(source.uri,
                httpHeaders: source.headers)) {
    _session = stories.epoch;
    _elapsed = elapsed ?? (() => _watch.elapsed);
    index = args.initialIndex;
    stories.addListener(_sessionChanged);
  }
  void _sessionChanged() {
    if (!current) invalidate();
  }

  void _clearMedia() {
    final bytes = image;
    image = null;
    final player = video;
    video = null;
    if (bytes != null) unawaited(MemoryImage(bytes).evict());
    if (player != null) {
      player.removeListener(_videoChanged);
      unawaited(player.dispose());
    }
  }

  void invalidate({bool unavailable = true}) {
    _generation++;
    _tick?.cancel();
    _expiry?.cancel();
    _revalidate?.cancel();
    _clearMedia();
    detail = null;
    this.unavailable = unavailable;
    _verifying = false;
    loading = sending = deleting = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> load({int? at, bool restore = false}) async {
    if (!current || !_active) return;
    final target = at ?? index;
    if (target < 0 || target >= args.ids.length) {
      completed = true;
      invalidate(unavailable: false);
      return;
    }
    final saved = restore && target == index ? progress : 0.0;
    if (target != index) _replyKey = _replyBody = null;
    invalidate(unavailable: false);
    final generation = _generation;
    index = target;
    progress = saved;
    loading = true;
    error = null;
    notifyListeners();
    final start = _elapsed();
    VideoPlayerController? pending;
    try {
      final loaded = await stories.repository.detail(args.ids[index]);
      if (!current || !_active || generation != _generation) return;
      if (loaded.id != args.ids[index]) {
        throw const FormatException('Wrong Story');
      }
      _deadline = _elapsed() +
          loaded.expiresAt.difference(loaded.serverNow) -
          (_elapsed() - start);
      if (_deadline <= _elapsed()) {
        invalidate();
        return;
      }
      detail = loaded;
      // Expiry continues through download, initialization, keyboard and paused progress.
      _expiry = Timer(_deadline - _elapsed(), invalidate);
      if (loaded.media.video) {
        pending = _videoFactory(stories.repository.video(loaded));
        await pending.initialize().timeout(const Duration(seconds: 15));
        if (!current ||
            !_active ||
            generation != _generation ||
            _elapsed() >= _deadline) {
          await pending.dispose();
          return;
        }
        if (pending.value.duration <= Duration.zero ||
            pending.value.duration > const Duration(seconds: 15)) {
          throw const FormatException('Video limit');
        }
        video = pending;
        pending = null;
        video!.addListener(_videoChanged);
        if (saved > 0) {
          await video!.seekTo(Duration(
              milliseconds:
                  (saved * video!.value.duration.inMilliseconds).round()));
        }
      } else {
        final bytes = await stories.repository.image(loaded);
        if (!current ||
            !_active ||
            generation != _generation ||
            _elapsed() >= _deadline) {
          return;
        }
        image = bytes;
      }
      if (!current || !_active || generation != _generation) return;
      loading = false;
      _lastTick = _elapsed();
      _tick =
          Timer.periodic(const Duration(milliseconds: 50), (_) => _advance());
      _revalidate = Timer.periodic(const Duration(seconds: 15), (_) {
        if (!sending) unawaited(_verify());
      });
      _syncPlayback();
      notifyListeners();
      unawaited(_seen(loaded.id, generation));
    } catch (_) {
      await pending?.dispose();
      if (current && generation == _generation) {
        error = 'Chưa thể mở tin. Vui lòng thử lại.';
        invalidate();
      }
    }
  }

  Future<void> _seen(int id, int generation) async {
    try {
      await stories.repository.seen(id);
    } catch (_) {
      if (current && generation == _generation) invalidate();
    }
  }

  Future<void> _verify() async {
    final selected = detail;
    if (!available || selected == null || _verifying) return;
    _verifying = true;
    final generation = _generation, start = _elapsed();
    try {
      final fresh = await stories.repository.detail(selected.id);
      if (!current || !_active || generation != _generation) return;
      final deadline = start + fresh.expiresAt.difference(fresh.serverNow);
      if (fresh.id != selected.id || deadline <= _elapsed()) {
        invalidate();
        return;
      }
      detail = fresh;
      if (deadline < _deadline) {
        _deadline = deadline;
        _expiry?.cancel();
        _expiry = Timer(_deadline - _elapsed(), invalidate);
      }
      notifyListeners();
    } catch (_) {
      if (current && generation == _generation) invalidate();
    } finally {
      if (generation == _generation) _verifying = false;
    }
  }

  void _videoChanged() {
    if (video?.value.hasError == true) invalidate();
  }

  void _advance() {
    if (!available) {
      if (current && !loading) invalidate();
      return;
    }
    final now = _elapsed(), delta = now - _lastTick;
    _lastTick = now;
    if (!_paused && !sending) {
      progress = video != null
          ? video!.value.position.inMicroseconds /
              video!.value.duration.inMicroseconds
          : progress +
              delta.inMicroseconds / const Duration(seconds: 5).inMicroseconds;
      if (progress >= 1) {
        unawaited(next());
        return;
      }
      notifyListeners();
    }
  }

  Future<void> next() => load(at: index + 1);
  Future<void> previous() => load(at: index > 0 ? index - 1 : 0);
  void pause(bool paused) {
    _paused = paused;
    _lastTick = _elapsed();
    _syncPlayback();
  }

  void _syncPlayback() {
    final player = video;
    if (player == null) return;
    unawaited(
        (available && !_paused && !sending ? player.play() : player.pause())
            .catchError((Object _) {
      if (current) invalidate();
    }));
  }

  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    if (!active) {
      invalidate(unavailable: false);
    } else {
      unawaited(load(restore: true));
    }
  }

  Future<bool> reply(String body) async {
    final selected = detail;
    if (!available ||
        own ||
        selected == null ||
        sending ||
        body.trim().isEmpty ||
        body.runes.length > 2000) {
      return false;
    }
    if (_replyBody != body) {
      _replyKey = newChatId();
      _replyBody = body;
    }
    final generation = _generation, key = _replyKey!;
    sending = true;
    _syncPlayback();
    notifyListeners();
    try {
      final sent = await stories.repository.reply(selected.id, key, body);
      if (!current || generation != _generation) return false;
      if (sent.type != ChatMessageType.storyReply ||
          sent.storyId != selected.id ||
          sent.clientMessageId != key ||
          sent.body != body ||
          sent.senderId != stories.userId) {
        throw const FormatException('Noncanonical Story reply');
      }
      sentConversation = sent.conversationId;
      _replyKey = _replyBody = null;
      if (onMessage != null) {
        unawaited(onMessage!(sent).catchError((Object _) {}));
      }
      return true;
    } catch (failure) {
      if (current &&
          generation == _generation &&
          failure is ApiException &&
          ['STORY_UNAVAILABLE', 'AUTH_REQUIRED', 'SESSION_CHANGED']
              .contains(failure.code)) {
        invalidate();
      }
      return false;
    } finally {
      if (current && generation == _generation) {
        sending = false;
        _syncPlayback();
        notifyListeners();
      }
    }
  }

  Future<bool> delete() async {
    final selected = detail;
    if (!available || !own || selected == null || deleting) return false;
    deleting = true;
    notifyListeners();
    final generation = _generation;
    try {
      await stories.repository.delete(selected.id);
      if (!current || generation != _generation) return false;
      invalidate();
      unawaited(stories.load());
      return true;
    } catch (_) {
      if (current && generation == _generation) {
        error = 'Chưa xóa được tin. Vui lòng thử lại.';
      }
      return false;
    } finally {
      if (current && generation == _generation) {
        deleting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    stories.removeListener(_sessionChanged);
    invalidate();
    super.dispose();
  }
}
