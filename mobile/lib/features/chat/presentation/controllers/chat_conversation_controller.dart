import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_realtime.dart';
import 'chat_inbox_controller.dart';

String newChatId() {
  final random = Random.secure();
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

class PendingChatText {
  final String clientMessageId, body;
  final DateTime createdAt = DateTime.now();
  bool sending = false;
  String? error;
  PendingChatText(this.clientMessageId, this.body);
}

class ChatConversationController extends ChangeNotifier {
  final int id;
  final ChatInboxController inbox;
  final Map<int, ChatMessage> _messages = {};
  final List<PendingChatText> pending = [];
  ChatConversation? conversation;
  bool loading = false, loadingOlder = false, hasMore = false;
  String? error, readError;
  int? _before;
  int _epoch = 0;
  int _acknowledgedRead = 0;
  bool _disposed = false, _reading = false;
  bool _accessDenied = false;
  late final int _sessionTag;
  StreamSubscription<ChatLiveEvent>? _live;
  bool _resyncAgain = false;
  int peerReadSequence = 0;
  int get viewerId => inbox.userId ?? -1;
  List<ChatMessage> get messages => _messages.values.toList()
    ..sort((a, b) => b.sequence.compareTo(a.sequence));
  ChatConversationController(this.id, this.inbox) {
    _sessionTag = inbox.sessionEpoch;
    inbox.addSessionEndListener(clear);
    inbox.addListener(_summaryChanged);
    _live = inbox.realtime?.events.listen(_onLive);
    inbox.realtime?.subscribe(id);
    _summaryChanged();
  }
  void _summaryChanged() {
    if (_sessionTag != inbox.sessionEpoch || _accessDenied) return;
    for (final item in inbox.items) {
      if (item.id == id) {
        conversation = item;
        peerReadSequence = max(peerReadSequence, item.peerLastReadSequence);
        final latest = item.lastMessage;
        final known = messages.isEmpty ? 0 : messages.first.sequence;
        if (latest != null && latest.sequence > known) {
          if (known > 0 && latest.sequence > known + 1 && !loading) {
            unawaited(refresh(fillGap: true));
          }
          _merge([latest]);
        }
        if (!_disposed) notifyListeners();
        break;
      }
    }
  }

  bool _current(int epoch) =>
      !_disposed &&
      epoch == _epoch &&
      inbox.userId != null &&
      _sessionTag == inbox.sessionEpoch;
  void _onLive(ChatLiveEvent event) {
    if (!_current(_epoch)) return;
    if (event.kind == ChatLiveKind.resync ||
        (event.kind == ChatLiveKind.subscribed && event.conversationId == id)) {
      refresh(fillGap: true);
    }
    if (event.conversationId != id) return;
    if (_accessDenied) return;
    if (event.kind == ChatLiveKind.message) {
      final known = messages.isEmpty ? 0 : messages.first.sequence;
      if (event.message!.sequence > known + 1) refresh(fillGap: true);
      _merge([event.message!]);
      notifyListeners();
    }
    if (event.kind == ChatLiveKind.read) {
      if (event.readerId == conversation?.peer.id) {
        peerReadSequence = max(peerReadSequence, event.lastReadSequence!);
        notifyListeners();
      }
      unawaited(inbox.refreshConversation(id));
    }
  }

  void clear() {
    _epoch++;
    inbox.realtime?.unsubscribe(id);
    _messages.clear();
    pending.clear();
    conversation = null;
    loading = loadingOlder = false;
    error = readError = null;
    hasMore = false;
    _before = null;
    _acknowledgedRead = 0;
    peerReadSequence = 0;
    _accessDenied = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh({bool fillGap = false}) async {
    if (!_current(_epoch)) return;
    if (loading) {
      _resyncAgain = _resyncAgain || fillGap;
      return;
    }
    final epoch = _epoch;
    final known = messages.isEmpty ? 0 : messages.first.sequence;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final c = await inbox.repository.conversation(id);
      if (!_current(epoch)) return;
      _accessDenied = false;
      var slice = await inbox.repository.messages(id);
      if (!_current(epoch)) return;
      conversation = c;
      inbox.accept(c);
      _merge(slice.content);
      var pages = 0;
      while (fillGap &&
          known > 0 &&
          slice.hasMore &&
          slice.nextBeforeSequence != null &&
          slice.content.isNotEmpty &&
          slice.content.last.sequence > known) {
        if (++pages > 1000) throw StateError('History resync limit');
        slice = await inbox.repository
            .messages(id, beforeSequence: slice.nextBeforeSequence);
        if (!_current(epoch)) return;
        _merge(slice.content);
      }
      _before = _before == null
          ? slice.nextBeforeSequence
          : (slice.nextBeforeSequence == null
              ? _before
              : min(_before!, slice.nextBeforeSequence!));
      hasMore = slice.hasMore;
    } catch (e) {
      if (_current(epoch)) {
        if (e is ApiException && (e.statusCode == 403 || e.statusCode == 404)) {
          _messages.clear();
          pending.clear();
          conversation = null;
          _accessDenied = true;
        }
        error = chatError(e);
      }
    } finally {
      if (_current(epoch)) {
        loading = false;
        notifyListeners();
        if (_resyncAgain) {
          _resyncAgain = false;
          unawaited(refresh(fillGap: true));
        }
      }
    }
  }

  void _merge(Iterable<ChatMessage> values) {
    for (final message in values) {
      if (message.conversationId != id) continue;
      _messages[message.id] = message;
      if (message.senderId == viewerId) {
        pending
            .removeWhere((p) => p.clientMessageId == message.clientMessageId);
      }
    }
  }

  void receivePersisted(ChatMessage message) {
    if (!_current(_epoch)) return;
    _merge([message]);
    notifyListeners();
  }

  Future<void> loadOlder() async {
    if (loading || loadingOlder || !hasMore || _before == null) return;
    final epoch = _epoch;
    loadingOlder = true;
    error = null;
    notifyListeners();
    try {
      final slice =
          await inbox.repository.messages(id, beforeSequence: _before);
      if (!_current(epoch)) return;
      _merge(slice.content);
      _before = slice.nextBeforeSequence;
      hasMore = slice.hasMore;
    } catch (e) {
      if (_current(epoch)) error = chatError(e);
    } finally {
      if (_current(epoch)) {
        loadingOlder = false;
        notifyListeners();
      }
    }
  }

  Future<bool> sendText(String body) async {
    if (conversation?.canSend != true ||
        body.trim().isEmpty ||
        body.runes.length > 2000) {
      return false;
    }
    final item = PendingChatText(newChatId(), body);
    pending.add(item);
    notifyListeners();
    await retry(item);
    return true;
  }

  Future<void> retry(PendingChatText item) async {
    if (item.sending ||
        !pending.contains(item) ||
        conversation?.canSend != true) {
      return;
    }
    final epoch = _epoch;
    item.sending = true;
    item.error = null;
    notifyListeners();
    try {
      final message = await inbox.repository.send(id,
          clientMessageId: item.clientMessageId,
          type: ChatMessageType.text,
          body: item.body);
      if (!_current(epoch)) return;
      _merge([message]);
      final summary = await inbox.repository.conversation(id);
      if (_current(epoch)) inbox.accept(summary);
    } catch (e) {
      if (_current(epoch) && pending.contains(item)) item.error = chatError(e);
      if (_current(epoch) && e is ApiException && e.statusCode == 403) {
        unawaited(inbox.refreshConversation(id));
      }
    } finally {
      if (_current(epoch)) {
        item.sending = false;
        notifyListeners();
      }
    }
  }

  Future<void> markRead() async {
    if (_reading || !_current(_epoch) || messages.isEmpty) return;
    final latest = messages.first;
    if (latest.sequence <=
        max(_acknowledgedRead, conversation?.myLastReadSequence ?? 0)) {
      return;
    }
    final epoch = _epoch;
    _reading = true;
    try {
      final state = await inbox.repository.read(id, latest.id);
      if (!_current(epoch)) return;
      _acknowledgedRead = max(_acknowledgedRead, state.lastReadSequence);
      readError = null;
      final summary = await inbox.repository.conversation(id);
      if (_current(epoch)) inbox.accept(summary);
    } catch (e) {
      if (_current(epoch)) readError = chatError(e);
    } finally {
      _reading = false;
      if (_current(epoch)) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    inbox.removeListener(_summaryChanged);
    inbox.realtime?.unsubscribe(id);
    _live?.cancel();
    inbox.removeSessionEndListener(clear);
    super.dispose();
  }
}
