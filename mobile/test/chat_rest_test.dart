import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/chat/data/repositories/chat_api_repository.dart';
import 'package:cirvia_mobile/features/chat/data/chat_codec.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'support/chat_fixture.dart';

void main() {
  test('real REST paths, exclusive history cursor and Unicode JSON round trip',
      () async {
    const text = 'Xin chào 👩🏽‍💻 👨‍👩‍👧‍👦 🇻🇳 e\u0301';
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        final j = jsonDecode(request.body) as Map;
        expect(j['body'], text);
        expect(j['type'], 'TEXT');
        expect(j.containsKey('senderId'), false);
        return http.Response(
            jsonEncode({
              'id': 9,
              'conversationId': 10,
              'sequence': 9,
              'senderId': 1,
              'clientMessageId': j['clientMessageId'],
              'type': 'TEXT',
              'body': j['body'],
              'createdAt': '2026-11-19T08:00:00Z',
              'readByRecipient': false,
              'attachment': null
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response(
          '{"content":[],"hasMore":false,"nextBeforeSequence":null}', 200);
    }));
    api.setAuthToken('test-only');
    final repo = ChatApiRepository(api);
    final message = await repo.send(10,
        clientMessageId: newChatId(), type: ChatMessageType.text, body: text);
    expect(message.body, text);
    await repo.messages(10, beforeSequence: 9);
    expect(requests.last.url.path, '/api/v1/conversations/10/messages');
    expect(requests.last.url.queryParameters,
        {'limit': '30', 'beforeSequence': '9'});
    expect(requests.last.headers['Authorization'], 'Bearer test-only');
  });
  test('unavailable peer never retains restricted profile fields', () {
    final c = decodeConversation({
      'id': 10,
      'peer': {
        'id': 2,
        'available': false,
        'displayName': 'restricted',
        'avatarId': '/restricted'
      },
      'createdAt': '2026-11-19T08:00:00Z',
      'lastActivityAt': '2026-11-19T08:00:00Z',
      'unreadCount': 0,
      'canSend': false,
      'myLastReadSequence': 0,
      'peerLastReadSequence': 0,
      'lastMessage': null
    });
    expect(c.peer.displayName, isNull);
    expect(c.peer.avatarId, isNull);
    expect(c.canSend, false);
  });
  test('inbox requests real next page and deduplicates conversation IDs',
      () async {
    final repo = ChatFixture()
      ..list = (page) async => ChatConversationPage(
          [chatConversation(id: page == 0 ? 10 : 11)], page, 2, 2);
    final c = ChatInboxController(repo)..bindSession(1);
    await Future<void>.delayed(Duration.zero);
    await c.loadMore();
    expect(c.items.map((e) => e.id).toSet(), {10, 11});
    expect(c.hasMore, false);
    c.dispose();
  });
  test('failed send retries the same UUID and merges persisted result once',
      () async {
    var attempt = 0;
    final repo = ChatFixture()
      ..sending = (key, body) async {
        if (attempt++ == 0) {
          throw ApiException('Timeout', code: 'NETWORK_TIMEOUT');
        }
        return chatMessage(2, clientId: key, sender: 1, body: body!);
      };
    final inbox = ChatInboxController(repo)..bindSession(1);
    final c = ChatConversationController(10, inbox);
    await c.refresh();
    await c.sendText('👋');
    expect(c.pending.single.error, isNotNull);
    final key = c.pending.single.clientMessageId;
    await c.retry(c.pending.single);
    expect(repo.keys, [key, key]);
    expect(c.pending, isEmpty);
    expect(c.messages.where((m) => m.clientMessageId == key).length, 1);
    c.dispose();
    inbox.dispose();
  });
  test('late history from previous login cannot expose private chat', () async {
    final completer = Completer<ChatMessageSlice>();
    final repo = ChatFixture()..history = (_) => completer.future;
    final inbox = ChatInboxController(repo)..bindSession(1);
    final c = ChatConversationController(10, inbox);
    final loading = c.refresh();
    await Future<void>.delayed(Duration.zero);
    inbox.bindSession(3);
    completer.complete(ChatMessageSlice([chatMessage(1)], false, null));
    await loading;
    expect(c.messages, isEmpty);
    expect(c.pending, isEmpty);
    c.dispose();
    inbox.dispose();
  });
  test('older history uses server cursor and keeps sequence order', () async {
    final repo = ChatFixture()
      ..history = (before) async => before == null
          ? ChatMessageSlice([chatMessage(5), chatMessage(4)], true, 4)
          : ChatMessageSlice([chatMessage(3)], false, null);
    repo.summary = chatConversation(last: 5);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final c = ChatConversationController(10, inbox);
    await c.refresh();
    await c.loadOlder();
    expect(repo.cursors, [null, 4]);
    expect(c.messages.map((m) => m.sequence), [5, 4, 3]);
    c.dispose();
    inbox.dispose();
  });
}
