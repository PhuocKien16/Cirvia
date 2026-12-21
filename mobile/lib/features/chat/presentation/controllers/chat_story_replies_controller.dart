import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../stories/domain/story_models.dart';
import '../../../stories/domain/story_repository.dart';
import '../../domain/models/chat_models.dart';
import 'chat_conversation_controller.dart';

class ChatStoryRepliesController extends ChangeNotifier {
  final ChatConversationController chat;
  final StoryRepository repository;
  final Map<int, StoryReplyPreview> previews = {};
  final Map<int, Duration> _deadlines = {};
  final Stopwatch _watch = Stopwatch()..start();
  Set<int> _ids = {};
  late final int _session;
  int _revision = 0;
  bool _active = false, _disposed = false, loading = false;
  String? error;
  int? opening;
  Timer? _poll, _expiry;
  bool get current =>
      !_disposed &&
      _session == chat.inbox.sessionEpoch &&
      chat.inbox.userId != null;
  ChatStoryRepliesController(this.chat, this.repository) {
    _session = chat.inbox.sessionEpoch;
    chat.addListener(_changed);
    chat.inbox.addSessionEndListener(clear);
  }
  void _changed() {
    final ids = chat.messages
        .where((m) => m.type == ChatMessageType.storyReply)
        .map((m) => m.id)
        .toSet();
    if (!setEquals(ids, _ids)) {
      _ids = ids;
      if (_active) unawaited(refresh());
    }
  }

  void clear() {
    _revision++;
    previews.clear();
    _deadlines.clear();
    loading = false;
    error = null;
    opening = null;
    if (!current) {
      _poll?.cancel();
      _expiry?.cancel();
      _active = false;
    }
    if (!_disposed) notifyListeners();
  }

  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    _poll?.cancel();
    _expiry?.cancel();
    clear();
    if (active && current) {
      _ids = chat.messages
          .where((m) => m.type == ChatMessageType.storyReply)
          .map((m) => m.id)
          .toSet();
      unawaited(refresh());
      _poll = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
      _expiry =
          Timer.periodic(const Duration(milliseconds: 200), (_) => _expire());
    }
  }

  void _expire() {
    var changed = false;
    for (final id in _deadlines.keys.toList()) {
      if (_watch.elapsed >= _deadlines[id]!) {
        final old = previews[id];
        if (old != null) {
          previews[id] = StoryReplyPreview(id, old.storyId, null);
        }
        _deadlines.remove(id);
        changed = true;
      }
    }
    if (changed && !_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (!current || !_active) return;
    final revision = ++_revision;
    previews.clear();
    _deadlines.clear();
    error = null;
    loading = _ids.isNotEmpty;
    notifyListeners();
    try {
      final ids = _ids.toList(),
          fresh = <int, StoryReplyPreview>{},
          deadlines = <int, Duration>{};
      for (var offset = 0; offset < ids.length; offset += 50) {
        final batch = ids.sublist(offset, (offset + 50).clamp(0, ids.length)),
            start = _watch.elapsed;
        final rows = await repository.previews(chat.id, batch);
        if (!current || !_active || revision != _revision) return;
        if (!setEquals(batch.toSet(), rows.map((p) => p.messageId).toSet())) {
          throw const FormatException('Invalid Story batch');
        }
        for (final row in rows) {
          if (!chat.messages
              .any((m) => m.id == row.messageId && m.storyId == row.storyId)) {
            throw const FormatException('Invalid Story reference');
          }
          final story = row.story;
          if (story != null) {
            if (story.id != row.storyId) {
              throw const FormatException('Wrong Story');
            }
            final deadline =
                start + story.expiresAt.difference(story.serverNow);
            if (deadline <= _watch.elapsed) {
              fresh[row.messageId] =
                  StoryReplyPreview(row.messageId, row.storyId, null);
              continue;
            }
            deadlines[row.messageId] = deadline;
          }
          fresh[row.messageId] = row;
        }
      }
      if (current && _active && revision == _revision) {
        previews.addAll(fresh);
        _deadlines.addAll(deadlines);
      }
    } catch (_) {
      if (current && revision == _revision) {
        error = 'Chưa kiểm tra được tin. Vui lòng thử lại.';
      }
    } finally {
      if (current && revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<StoryViewerArgs?> open(int messageId) async {
    if (!current || !_active || opening != null) return null;
    final message = chat.messages
        .where((m) => m.id == messageId && m.type == ChatMessageType.storyReply)
        .firstOrNull;
    if (message?.storyId == null) return null;
    final revision = _revision;
    opening = messageId;
    notifyListeners();
    try {
      final story = await repository.detail(message!.storyId!);
      if (!current ||
          !_active ||
          revision != _revision ||
          story.id != message.storyId ||
          !story.expiresAt.isAfter(story.serverNow)) {
        return null;
      }
      return StoryViewerArgs([story.id]);
    } catch (_) {
      if (current && revision == _revision) {
        previews.remove(messageId);
        error = 'Tin đã hết hạn hoặc không còn khả dụng';
      }
      return null;
    } finally {
      opening = null;
      if (current) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _poll?.cancel();
    _expiry?.cancel();
    previews.clear();
    _deadlines.clear();
    chat.removeListener(_changed);
    chat.inbox.removeSessionEndListener(clear);
    super.dispose();
  }
}
