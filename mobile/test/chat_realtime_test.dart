import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/chat/data/chat_realtime_client.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_realtime.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'support/chat_fixture.dart';
import 'support/auth_session_fixture.dart';

class LiveFixture implements ChatRealtime {
  final stream = StreamController<ChatLiveEvent>.broadcast();
  final subscriptions = <int>{};
  @override
  Stream<ChatLiveEvent> get events => stream.stream;
  void emit(ChatLiveEvent event) => stream.add(event);
  @override
  void start(int userId) {}
  @override
  void stop() {}
  @override
  void setActive(bool active) {}
  @override
  void subscribe(int id) {
    subscriptions.add(id);
  }

  @override
  void unsubscribe(int id) {
    subscriptions.remove(id);
  }
}

Future<void> settleChat() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

class ReadFixture extends ChatFixture {
  @override
  Future<ChatReadState> read(int id, int lastReadMessageId) async {
    reads++;
    summary = chatConversation(last: 3, myRead: 3, unread: 0);
    return ChatReadState(id, 3, 0);
  }
}

void main() {
  test('socket URI drops credentials, query and fragments from configured API',
      () {
    final uri = ChatRealtimeClient.socketUri(Uri.parse(
        'https://user:password@example.test:9443/api/v1?token=test#fragment'));
    expect(uri.toString(), 'wss://example.test:9443/ws/chat');
    expect(uri.hasQuery, false);
    expect(uri.userInfo, isEmpty);
  });
  test(
      'read ACK refreshes absolute unread count and cannot ACK the same watermark twice',
      () async {
    final repo = ReadFixture()..summary = chatConversation(last: 3, unread: 3);
    repo.history = (_) async => ChatMessageSlice(
        [chatMessage(3), chatMessage(2), chatMessage(1)], false, null);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final c = ChatConversationController(10, inbox);
    await c.refresh();
    await settleChat();
    expect(inbox.unreadTotal.value, 3);
    await c.markRead();
    await c.markRead();
    expect(repo.reads, 1);
    expect(inbox.unreadTotal.value, 0);
    c.dispose();
    inbox.dispose();
  });
  test(
      'total badge scans every backend page, uses message count, hides partial count',
      () async {
    final pages = <int>[];
    final repo = ChatFixture()
      ..list = (page) async {
        pages.add(page);
        return ChatConversationPage(
            [chatConversation(id: 10 + page, unread: page == 0 ? 4 : 7)],
            page,
            2,
            2);
      };
    final inbox = ChatInboxController(repo)..bindSession(1);
    await settleChat();
    expect(inbox.unreadTotal.value, 11);
    expect(pages, containsAll([0, 1]));
    repo.list = (page) async {
      if (page == 1) throw const SocketException('offline');
      return ChatConversationPage([chatConversation(unread: 4)], 0, 2, 2);
    };
    await inbox.synchronizeUnread();
    expect(inbox.unreadTotal.value, isNull);
    inbox.dispose();
  });
  test(
      'duplicate or reordered summaries cannot increment unread or rewind read cursor',
      () async {
    final live = LiveFixture(), repo = ChatFixture();
    final inbox = ChatInboxController(repo, realtime: live)..bindSession(1);
    await settleChat();
    final summary = chatConversation(unread: 3, last: 5, myRead: 2);
    live.emit(ChatLiveEvent(ChatLiveKind.summary,
        conversationId: 10, conversation: summary));
    live.emit(ChatLiveEvent(ChatLiveKind.summary,
        conversationId: 10, conversation: summary));
    await settleChat();
    expect(inbox.unreadTotal.value, 3);
    live.emit(ChatLiveEvent(ChatLiveKind.summary,
        conversationId: 10,
        conversation: chatConversation(unread: 9, last: 4, myRead: 1)));
    await settleChat();
    expect(inbox.items.single.unreadCount, 3);
    expect(inbox.items.single.myLastReadSequence, 2);
    inbox.dispose();
    await live.stream.close();
  });
  test(
      'reconnect fetches every missing history page and deduplicates REST/live IDs',
      () async {
    final live = LiveFixture(), repo = ChatFixture();
    final inbox = ChatInboxController(repo, realtime: live)..bindSession(1);
    final c = ChatConversationController(10, inbox);
    await c.refresh();
    repo.history = (before) async => before == null
        ? ChatMessageSlice([chatMessage(5), chatMessage(4)], true, 4)
        : ChatMessageSlice(
            [chatMessage(3), chatMessage(2), chatMessage(1)], false, null);
    live.emit(const ChatLiveEvent(ChatLiveKind.subscribed, conversationId: 10));
    live.emit(ChatLiveEvent(ChatLiveKind.message,
        conversationId: 10, message: chatMessage(5)));
    await settleChat();
    expect(c.messages.map((m) => m.sequence), [5, 4, 3, 2, 1]);
    live.emit(const ChatLiveEvent(ChatLiveKind.read,
        conversationId: 10, readerId: 2, lastReadSequence: 5));
    live.emit(const ChatLiveEvent(ChatLiveKind.read,
        conversationId: 10, readerId: 2, lastReadSequence: 2));
    await settleChat();
    expect(c.peerReadSequence, 5);
    c.dispose();
    inbox.dispose();
    await live.stream.close();
  });
  test(
      'nonremembered login authenticates T28 with the active REST credential, without persisting it',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final frames = <Map<String, dynamic>>[];
    final done = Completer<void>();
    WebSocket? accepted;
    final handler = server.listen((request) async {
      expect(request.uri.path, '/ws/chat');
      expect(request.uri.hasQuery, false);
      accepted = await WebSocketTransformer.upgrade(request,
          protocolSelector: (protocols) =>
              protocols.contains('cirvia.chat.v1') ? 'cirvia.chat.v1' : null);
      accepted!.listen((raw) {
        final j = Map<String, dynamic>.from(jsonDecode(raw as String) as Map);
        frames.add(j);
        if (j['type'] == 'AUTH') {
          accepted!.add(jsonEncode({
            'type': 'AUTHENTICATED',
            'userId': 1,
            'protocol': 'cirvia.chat.v1',
            'expiresAt': '2027-01-01T00:00:00Z'
          }));
        }
        if (j['type'] == 'SUBSCRIBE') {
          accepted!.add('{"type":"SUBSCRIBED","conversationId":10}');
        }
      }, onDone: () {
        if (!done.isCompleted) done.complete();
      });
    });
    final auth = AuthTestHarness();
    addTearDown(auth.auth.dispose);
    expect(
        await auth.auth
            .login('a@cirvia.test', 'test-fixture-password', rememberMe: false),
        true);
    expect(await auth.sessions.getToken(), isNull);
    final activeToken = await auth.api.tokenForAuthenticatedTransport();
    expect(activeToken, isNotNull);
    final client = ChatRealtimeClient(
        tokenProvider: auth.api.tokenForAuthenticatedTransport,
        verifySession: () async {},
        endpoint: Uri.parse('ws://127.0.0.1:${server.port}/ws/chat'));
    final subscribed = client.events
        .firstWhere((e) => e.kind == ChatLiveKind.subscribed)
        .timeout(const Duration(seconds: 4));
    client.start(1);
    client.subscribe(10);
    await subscribed;
    expect(frames.first['authorization'], 'Bearer $activeToken');
    expect(
        frames
            .where((f) => f['type'] != 'AUTH')
            .any((f) => f.containsKey('authorization')),
        false);
    await auth.auth.logout();
    expect(await auth.api.tokenForAuthenticatedTransport(), isNull);
    expect(await auth.sessions.getToken(), isNull);
    client.stop();
    await done.future.timeout(const Duration(seconds: 3));
    await client.dispose();
    await accepted?.close();
    await handler.cancel();
    await server.close(force: true);
  });
}
