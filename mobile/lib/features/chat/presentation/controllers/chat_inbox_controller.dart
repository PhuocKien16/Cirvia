import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/repositories/chat_realtime.dart';

class ChatInboxController extends ChangeNotifier {
  final ChatRepository repository;
  final ChatRealtime? realtime;
  StreamSubscription<ChatLiveEvent>? _live;
  Timer? _poll, _recount;
  ChatInboxController(this.repository, {this.realtime}) {
    _live = realtime?.events.listen(_onLive);
  }
  final Map<int, ChatConversation> _known = {};
  int _change = 0;
  bool _counting = false, _completeCount = false, _disposed = false;
  bool realtimeAvailable = false;
  final Map<int, ChatConversation> _items = {};
  final Set<VoidCallback> _sessionEndListeners = {};
  int? userId;
  int _epoch = 0, _page = -1, _pages = 0;
  bool loading = false, loadingMore = false, starting = false;
  String? error, startError;
  final ValueNotifier<int?> unreadTotal = ValueNotifier(null);
  List<ChatConversation> get items => _items.values.toList()
    ..sort((a, b) {
      final time = b.lastActivityAt.compareTo(a.lastActivityAt);
      return time == 0 ? b.id.compareTo(a.id) : time;
    });
  bool get hasMore => _page + 1 < _pages;
  int get sessionEpoch => _epoch;
  void addSessionEndListener(VoidCallback listener) =>
      _sessionEndListeners.add(listener);
  void removeSessionEndListener(VoidCallback listener) =>
      _sessionEndListeners.remove(listener);
  void bindSession(int? id) {
    clear();
    userId = id;
    if (id != null) {
      refresh();
      realtime?.start(id);
      _poll = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    }
  }

  void clear() {
    _epoch++;
    _change++;
    _counting = false;
    _completeCount = false;
    _poll?.cancel();
    _recount?.cancel();
    realtime?.stop();
    realtimeAvailable = false;
    userId = null;
    _items.clear();
    _known.clear();
    _page = -1;
    _pages = 0;
    loading = loadingMore = starting = false;
    error = startError = null;
    unreadTotal.value = null;
    for (final listener in _sessionEndListeners.toList()) {
      listener();
    }
    notifyListeners();
  }

  void accept(ChatConversation conversation, {bool authoritative = true}) {
    if (userId == null) return;
    final previous = _known[conversation.id];
    if (previous != null &&
        (conversation.lastSequence < previous.lastSequence ||
            conversation.myLastReadSequence < previous.myLastReadSequence ||
            conversation.peerLastReadSequence <
                previous.peerLastReadSequence)) {
      _scheduleCount();
      return;
    }
    if (!authoritative &&
        previous != null &&
        previous.peer.available != conversation.peer.available) {
      unawaited(refreshConversation(conversation.id));
      if (conversation.peer.available) return;
    }
    _change++;
    _known[conversation.id] = conversation;
    _items[conversation.id] = conversation;
    if (_completeCount) _publishTotal();
    notifyListeners();
  }

  void _onLive(ChatLiveEvent event) {
    if (_disposed || userId == null) return;
    if (event.kind == ChatLiveKind.ready) {
      realtimeAvailable = true;
      refresh();
    }
    if (event.kind == ChatLiveKind.unavailable) {
      realtimeAvailable = false;
    }
    if (event.kind == ChatLiveKind.summary) {
      accept(event.conversation!, authoritative: false);
    }
    if (event.kind == ChatLiveKind.resync) {
      if (event.conversationId != null) {
        refreshConversation(event.conversationId!);
      } else {
        refresh();
      }
    }
    notifyListeners();
  }

  void setActive(bool active) {
    if (!active) realtimeAvailable = false;
    realtime?.setActive(active);
    _poll?.cancel();
    if (active && userId != null) {
      refresh();
      _poll = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    }
  }

  Future<void> refreshConversation(int id) async {
    final epoch = _epoch;
    try {
      final c = await repository.conversation(id);
      if (epoch == _epoch) accept(c);
    } catch (_) {
      if (epoch == _epoch) _scheduleCount();
    }
  }

  void _publishTotal() => unreadTotal.value =
      _known.values.fold<int>(0, (sum, c) => sum + c.unreadCount);
  void _scheduleCount() {
    if (_disposed || userId == null) return;
    _recount?.cancel();
    _recount = Timer(const Duration(milliseconds: 500), synchronizeUnread);
  }

  /// No global counter exists in T27: only publish after EVERY real page succeeds.
  /// Detect page movement/duplicates and concurrent frames; show unknown on partial data.
  Future<void> synchronizeUnread({ChatConversationPage? firstPage}) async {
    if (_counting || userId == null) return;
    final epoch = _epoch, change = _change;
    _counting = true;
    try {
      final head = firstPage ?? await repository.conversations();
      if (epoch != _epoch) return;
      final all = <int, ChatConversation>{
        for (final c in head.content) c.id: c
      };
      if (head.totalPages > 1000) throw StateError('Unread pagination limit');
      for (var page = 1; page < head.totalPages; page++) {
        final next = await repository.conversations(page: page);
        if (epoch != _epoch) return;
        if (next.number != page || next.totalElements != head.totalElements) {
          throw StateError('Inbox changed');
        }
        for (final c in next.content) {
          all[c.id] = c;
        }
      }
      if (epoch != _epoch) return;
      if (change != _change || all.length != head.totalElements) {
        _scheduleCount();
        return;
      }
      for (final entry in all.entries) {
        final old = _known[entry.key], c = entry.value;
        if (old != null &&
            (c.lastSequence < old.lastSequence ||
                c.myLastReadSequence < old.myLastReadSequence ||
                c.peerLastReadSequence < old.peerLastReadSequence)) {
          _scheduleCount();
          return;
        }
      }
      _known
        ..clear()
        ..addAll(all);
      _completeCount = true;
      _publishTotal();
    } catch (_) {
      if (epoch == _epoch) {
        _completeCount = false;
        unreadTotal.value = null;
      }
    } finally {
      if (epoch == _epoch) _counting = false;
    }
  }

  Future<void> refresh() async {
    if (userId == null || loading) return;
    final epoch = _epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.conversations();
      if (epoch != _epoch) return;
      _items.clear();
      for (final item in result.content) {
        final previous = _known[item.id];
        final current = previous != null &&
                (previous.lastSequence > item.lastSequence ||
                    previous.myLastReadSequence > item.myLastReadSequence ||
                    previous.peerLastReadSequence > item.peerLastReadSequence)
            ? previous
            : item;
        _items[item.id] = current;
        _known[item.id] = current;
      }
      _page = result.number;
      _pages = result.totalPages;
      unawaited(synchronizeUnread(firstPage: result));
    } catch (e) {
      if (epoch == _epoch) {
        error = chatError(e);
        _completeCount = false;
        unreadTotal.value = null;
      }
    } finally {
      if (epoch == _epoch) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (userId == null || loading || loadingMore || !hasMore) return;
    final epoch = _epoch;
    loadingMore = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.conversations(page: _page + 1);
      if (epoch != _epoch) return;
      for (final item in result.content) {
        _items[item.id] = _known[item.id] ?? item;
      }
      _page = result.number;
      _pages = result.totalPages;
    } catch (e) {
      if (epoch == _epoch) error = chatError(e);
    } finally {
      if (epoch == _epoch) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<ChatConversation?> start(int recipientId) async {
    if (userId == null || starting || recipientId == userId) return null;
    final epoch = _epoch;
    starting = true;
    startError = null;
    notifyListeners();
    try {
      final result = await repository.start(recipientId);
      if (epoch != _epoch) return null;
      accept(result);
      return result;
    } catch (e) {
      if (epoch == _epoch) startError = chatError(e);
      return null;
    } finally {
      if (epoch == _epoch) {
        starting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    _live?.cancel();
    unreadTotal.dispose();
    super.dispose();
  }
}

String chatError(Object error) {
  if (error is ApiException) {
    if (error.statusCode == 403) {
      return 'Hiện không thể nhắn tin. Hai bạn cần là bạn bè, tài khoản hoạt động và không chặn nhau.';
    }
    if (error.statusCode == 404) {
      return 'Cuộc trò chuyện hoặc nội dung không còn khả dụng với tài khoản này.';
    }
    return error.message;
  }
  return 'Không thể tải tin nhắn. Vui lòng thử lại.';
}
