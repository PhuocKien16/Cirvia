import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../posts/domain/models/post_model.dart';
import '../../../posts/domain/repositories/post_repository.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_share_repository.dart';
import 'chat_conversation_controller.dart';

/// Previews are short-lived, viewer-scoped reads, kept outside persisted message state.
class ChatSharedPostsController extends ChangeNotifier {
  final ChatConversationController chat;
  final ChatShareRepository repository;
  final PostRepository posts;
  final Map<int, SharedPostPreview> previews = {};
  Set<int> _ids = {};
  int _revision = 0;
  bool _active = false, _disposed = false;
  late final int _session;
  Timer? _timer;
  String? error;
  bool loading = false;
  int? opening;
  bool get _current =>
      !_disposed &&
      _session == chat.inbox.sessionEpoch &&
      chat.inbox.userId != null;
  ChatSharedPostsController(this.chat, this.repository, this.posts) {
    _session = chat.inbox.sessionEpoch;
    chat.addListener(_changed);
    chat.inbox.addSessionEndListener(clear);
  }
  void _changed() {
    final ids = chat.messages
        .where((m) => m.type == ChatMessageType.sharedPost)
        .map((m) => m.id)
        .toSet();
    if (!setEquals(ids, _ids)) {
      _ids = ids;
      if (_active) unawaited(refresh());
    }
  }

  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    _timer?.cancel();
    clear();
    if (value && _current) {
      _ids = chat.messages
          .where((m) => m.type == ChatMessageType.sharedPost)
          .map((m) => m.id)
          .toSet();
      unawaited(refresh());
      _timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
    }
  }

  void clear() {
    _revision++;
    previews.clear();
    error = null;
    loading = false;
    if (!_current) {
      _timer?.cancel();
      _active = false;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (!_current || !_active) return;
    final revision = ++_revision;
    previews.clear();
    error = null;
    loading = _ids.isNotEmpty;
    notifyListeners();
    final ids = _ids.toList();
    try {
      final fresh = <int, SharedPostPreview>{};
      for (var offset = 0; offset < ids.length; offset += 50) {
        final end = (offset + 50).clamp(0, ids.length);
        final batch = ids.sublist(offset, end);
        final rows = await repository.sharedPosts(chat.id, batch);
        if (!_current || !_active || revision != _revision) return;
        if (!setEquals(batch.toSet(), rows.map((p) => p.messageId).toSet())) {
          throw StateError('Incomplete preview batch');
        }
        for (final row in rows) {
          if (!chat.messages.any(
              (m) => m.id == row.messageId && m.sharedPostId == row.postId)) {
            throw StateError('Invalid preview reference');
          }
          fresh[row.messageId] = row;
        }
      }
      if (_current && _active && revision == _revision) previews.addAll(fresh);
    } catch (_) {
      if (_current && revision == _revision) {
        error = 'Chưa thể kiểm tra bài viết. Thử lại.';
      }
    } finally {
      if (_current && revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<PostModel?> open(int messageId) async {
    if (!_current || !_active || opening != null) return null;
    opening = messageId;
    notifyListeners();
    try {
      // Revalidate at tap time, then use the existing authorized post detail API.
      await refresh();
      if (!_current || !_active) return null;
      final preview = previews[messageId];
      if (preview?.available != true) return null;
      final post = await posts.getPostById(preview!.postId);
      if (!_current ||
          !_active ||
          post.visibility != 'PUBLISHED' ||
          post.id != preview.postId) {
        return null;
      }
      return post;
    } catch (_) {
      previews.remove(messageId);
      error =
          'Bài viết không còn khả dụng hoặc chưa thể tải. Vui lòng thử lại.';
      return null;
    } finally {
      opening = null;
      if (_current) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _timer?.cancel();
    previews.clear();
    chat.removeListener(_changed);
    chat.inbox.removeSessionEndListener(clear);
    super.dispose();
  }
}
