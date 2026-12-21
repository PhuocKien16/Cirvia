import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/network/api_exception.dart';
import '../../../friends/domain/models/friend_model.dart';
import '../../../friends/domain/repositories/friends_repository.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_share_repository.dart';
import 'chat_conversation_controller.dart';
import 'chat_inbox_controller.dart';

class PostShareController extends ChangeNotifier {
  final int postId;
  final FriendsRepository friends;
  final ChatInboxController inbox;
  final ChatShareRepository sharing;
  final List<FriendModel> items = [];
  final Map<int, String> _keys = {};
  final Map<int, int> _conversations = {};
  late final int _session;
  int _request = 0, _page = -1, _pages = 0;
  bool _disposed = false;
  bool choosing = false, loading = false, sending = false;
  String query = '';
  String? error, sendError;
  int? selectedId;
  ChatMessage? sent;
  Timer? _search;
  bool get hasMore => _page + 1 < _pages;
  bool get current =>
      !_disposed && inbox.userId != null && _session == inbox.sessionEpoch;

  PostShareController(this.postId, this.friends, this.inbox, this.sharing) {
    _session = inbox.sessionEpoch;
    inbox.addSessionEndListener(_ended);
  }
  void _ended() {
    _request++;
    _search?.cancel();
    items.clear();
    selectedId = null;
    sent = null;
    loading = sending = false;
    error = 'Phiên đăng nhập đã thay đổi. Vui lòng mở lại chia sẻ.';
    if (!_disposed) notifyListeners();
  }

  Future<void> choose() async {
    choosing = true;
    await load();
  }

  void search(String value) {
    if (sending || !current) return;
    query = value;
    _request++;
    items.clear();
    selectedId = null;
    loading = true;
    error = null;
    notifyListeners();
    _search?.cancel();
    _search = Timer(const Duration(milliseconds: 350), load);
  }

  Future<void> load({bool more = false}) async {
    if (!current || (more && (loading || !hasMore))) return;
    _search?.cancel();
    final request = ++_request, page = more ? _page + 1 : 0;
    loading = true;
    error = null;
    if (!more) {
      items.clear();
      selectedId = null;
    }
    notifyListeners();
    try {
      final result = await friends.getFriends(query: query.trim(), page: page);
      if (!current || request != _request) return;
      final known = items.map((f) => f.userId).toSet();
      items.addAll(result.items
          .where((f) => f.userId != inbox.userId && known.add(f.userId)));
      _page = result.currentPage;
      _pages = result.totalPages;
    } catch (e) {
      if (current && request == _request) error = chatError(e);
    } finally {
      if (current && request == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void select(int id) {
    if (!current ||
        sending ||
        sent != null ||
        !items.any((f) => f.userId == id)) {
      return;
    }
    selectedId = id;
    sendError = null;
    notifyListeners();
  }

  Future<int?> send() async {
    final recipient = selectedId;
    if (!current || sending || recipient == null || sent != null) return null;
    sending = true;
    sendError = null;
    notifyListeners();
    try {
      var conversationId = _conversations[recipient];
      if (conversationId == null) {
        final conversation = await inbox.repository.start(recipient);
        if (!current) return null;
        if (!conversation.canSend) {
          throw ApiException('Hiện không thể gửi tin đến người bạn này.',
              statusCode: 403);
        }
        inbox.accept(conversation);
        conversationId = conversation.id;
        _conversations[recipient] = conversationId;
      }
      final key = _keys.putIfAbsent(recipient, newChatId);
      final message = await sharing.share(conversationId,
          clientMessageId: key, postId: postId);
      if (!current) return null;
      if (message.type != ChatMessageType.sharedPost ||
          message.sharedPostId != postId ||
          message.clientMessageId != key ||
          message.conversationId != conversationId ||
          message.senderId != inbox.userId) {
        throw ApiException(
            'Máy chủ chưa xác nhận tin chia sẻ. Vui lòng thử lại.');
      }
      sent = message;
      unawaited(inbox.refreshConversation(conversationId));
      return conversationId;
    } catch (e) {
      if (current) sendError = chatError(e);
      return null;
    } finally {
      if (current) {
        sending = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _search?.cancel();
    inbox.removeSessionEndListener(_ended);
    super.dispose();
  }
}
