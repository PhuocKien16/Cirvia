import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/chat/data/repositories/chat_api_repository.dart';
import 'package:cirvia_mobile/features/chat/domain/models/chat_models.dart';
import 'package:cirvia_mobile/features/chat/domain/repositories/chat_share_repository.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_inbox_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_conversation_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/chat_shared_posts_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/controllers/post_share_controller.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/post_share_sheet.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/post_share_scope.dart';
import 'package:cirvia_mobile/features/chat/presentation/widgets/shared_post_card.dart';
import 'package:cirvia_mobile/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friends/domain/models/friend_model.dart';
import 'package:cirvia_mobile/features/friends/domain/repositories/friends_repository.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/repositories/post_repository.dart';
import 'package:cirvia_mobile/features/posts/presentation/widgets/post_interaction_bar.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/chat_fixture.dart';

ChatMessage sharedMessage(int id, {String key = 'key', int postId = 80}) =>
    ChatMessage(
        id: id,
        conversationId: 10,
        sequence: id,
        senderId: 1,
        clientMessageId: key,
        type: ChatMessageType.sharedPost,
        sharedPostId: postId,
        createdAt: chatEpoch,
        readByRecipient: false);
const authorized =
    SharedPostPreview(1, 80, true, 'Tác giả', 'Nội dung được phép', null);
const denied = SharedPostPreview(1, 80, false, null, null, null);

class ShareFixture implements ChatShareRepository {
  final keys = <String>[], batches = <List<int>>[];
  int attempts = 0;
  bool failOnce = false;
  Future<void>? beforeSend;
  List<SharedPostPreview> previews = [authorized];
  Future<List<SharedPostPreview>> Function(List<int>)? resolve;
  @override
  Future<ChatMessage> share(int conversationId,
      {required String clientMessageId, required int postId}) async {
    keys.add(clientMessageId);
    if (beforeSend != null) await beforeSend;
    if (failOnce && attempts++ == 0) {
      throw ApiException('Timeout', code: 'NETWORK_TIMEOUT');
    }
    return sharedMessage(1, key: clientMessageId, postId: postId);
  }

  @override
  Future<List<SharedPostPreview>> sharedPosts(
      int conversationId, List<int> messageIds) async {
    batches.add(List.of(messageIds));
    return resolve == null ? previews : await resolve!(messageIds);
  }
}

class FriendsFixture implements FriendsRepository {
  bool fail = false, empty = false;
  final queries = <String>[];
  @override
  Future<FriendsPage> getFriends(
      {int? ownerId, String query = '', int page = 0, int size = 20}) async {
    queries.add(query);
    if (fail) throw ApiException('Không thể tải bạn bè');
    return FriendsPage(
        items: empty || (query.isNotEmpty && query != 'Bạn')
            ? []
            : [
                FriendModel(
                    userId: 2,
                    displayName: 'Bạn Cirvia',
                    friendsSince: chatEpoch,
                    version: 1)
              ],
        totalElements: empty ? 0 : 1,
        totalPages: 1,
        currentPage: page,
        totalFriends: empty ? 0 : 1);
  }

  @override
  Future<RelationshipModel> unfriend(int userId, int version) =>
      throw UnimplementedError();
}

class PostsFixture implements PostRepository {
  int opens = 0;
  PostModel? result;
  @override
  Future<PostModel> getPostById(int id) async {
    opens++;
    if (result != null) return result!;
    throw ApiException('Không còn khả dụng', statusCode: 404);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('share uses real T30 JSON and unavailable preview discards all metadata',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((r) async {
      requests.add(r);
      if (r.method == 'POST') {
        final body = jsonDecode(r.body) as Map;
        expect(body, {
          'clientMessageId': 'test-key',
          'type': 'SHARED_POST',
          'sharedPostId': 80
        });
        return http.Response(
            jsonEncode({
              'id': 1,
              'conversationId': 10,
              'sequence': 1,
              'senderId': 1,
              'clientMessageId': 'test-key',
              'type': 'SHARED_POST',
              'sharedPostId': 80,
              'body': null,
              'attachment': null,
              'createdAt': '2026-11-19T08:00:00Z',
              'readByRecipient': false
            }),
            201);
      }
      return http.Response(
          jsonEncode([
            {
              'messageId': 1,
              'postId': 80,
              'available': false,
              'authorDisplayName': 'stale private name',
              'textExcerpt': 'stale private text',
              'thumbnailUrl': '/private.jpg'
            }
          ]),
          200);
    }))
      ..setAuthToken('test-only');
    final repo = ChatApiRepository(api);
    final sent = await repo.share(10, clientMessageId: 'test-key', postId: 80);
    expect(sent.sharedPostId, 80);
    expect(sent.preview, 'Đã chia sẻ một bài viết');
    final rows = await repo.sharedPosts(10, [1]);
    expect(requests.first.url.path, '/api/v1/conversations/10/messages');
    expect(requests.last.url.queryParameters, {'messageIds': '1'});
    expect(rows.single.authorDisplayName, isNull);
    expect(rows.single.textExcerpt, isNull);
    expect(rows.single.thumbnailUrl, isNull);
  });
  test(
      'picker requires selection, waits for persistence and reuses retry UUID and pair',
      () async {
    final repo = ChatFixture(), sharing = ShareFixture()..failOnce = true;
    final inbox = ChatInboxController(repo)..bindSession(1);
    final picker = PostShareController(80, FriendsFixture(), inbox, sharing);
    expect(await picker.send(), isNull);
    await picker.choose();
    picker.select(2);
    expect(await picker.send(), isNull);
    expect(picker.sent, isNull);
    expect(picker.sendError, isNotNull);
    final key = sharing.keys.single;
    expect(await picker.send(), 10);
    expect(sharing.keys, [key, key]);
    expect(repo.starts, 1);
    expect(await picker.send(), isNull);
    expect(sharing.keys.length, 2);
    picker.dispose();
    inbox.dispose();
  });
  test('session change clears picker and blocks later sends', () async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final sharing = ShareFixture();
    final picker = PostShareController(80, FriendsFixture(), inbox, sharing);
    await picker.choose();
    picker.select(2);
    inbox.bindSession(3);
    expect(picker.items, isEmpty);
    expect(await picker.send(), isNull);
    expect(sharing.keys, isEmpty);
    picker.dispose();
    inbox.dispose();
  });
  test(
      'pending share has no success, coalesces double taps and ignores old-session acknowledgement',
      () async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final gate = Completer<void>();
    final sharing = ShareFixture()..beforeSend = gate.future;
    final picker = PostShareController(80, FriendsFixture(), inbox, sharing);
    await picker.choose();
    picker.select(2);
    final pending = picker.send();
    await flush();
    expect(picker.sending, true);
    expect(picker.sent, isNull);
    expect(await picker.send(), isNull);
    expect(sharing.keys.length, 1);
    inbox.bindSession(3);
    gate.complete();
    expect(await pending, isNull);
    expect(picker.sent, isNull);
    picker.dispose();
    inbox.dispose();
  });
  test(
      'new chat controller resolves stored reference and tap fetches current source post',
      () async {
    const post = PostModel(
        id: 80,
        authorId: 1,
        authorDisplayName: 'A',
        authorEmail: '',
        text: 'Current source',
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
    final repo = ChatFixture()
      ..history =
          (_) async => ChatMessageSlice([sharedMessage(1)], false, null);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final chat = ChatConversationController(10, inbox);
    await chat.refresh();
    final posts = PostsFixture()..result = post;
    final sharing = ShareFixture();
    final cards = ChatSharedPostsController(chat, sharing, posts)
      ..setActive(true);
    await flush();
    expect(cards.previews[1]?.available, true);
    expect(await cards.open(1), same(post));
    expect(posts.opens, 1);
    cards.setActive(false);
    expect(cards.previews, isEmpty);
    cards.dispose();
    chat.dispose();
    inbox.dispose();
  });
  test(
      'batch previews revoke cached metadata, and inaccessible tap never opens post',
      () async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final chat = ChatConversationController(10, inbox)
      ..receivePersisted(sharedMessage(1));
    final sharing = ShareFixture(), posts = PostsFixture();
    final cards = ChatSharedPostsController(chat, sharing, posts)
      ..setActive(true);
    await flush();
    expect(cards.previews[1]?.textExcerpt, authorized.textExcerpt);
    sharing.previews = [denied];
    await cards.refresh();
    expect(cards.previews[1]?.textExcerpt, isNull);
    expect(await cards.open(1), isNull);
    expect(posts.opens, 0);
    cards.dispose();
    chat.dispose();
    inbox.dispose();
  });
  test(
      'late preview response cannot restore private data after route hidden or logout',
      () async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final chat = ChatConversationController(10, inbox)
      ..receivePersisted(sharedMessage(1));
    final response = Completer<List<SharedPostPreview>>();
    final sharing = ShareFixture()..resolve = (_) => response.future;
    final cards = ChatSharedPostsController(chat, sharing, PostsFixture())
      ..setActive(true);
    cards.setActive(false);
    response.complete([authorized]);
    await flush();
    expect(cards.previews, isEmpty);
    inbox.bindSession(3);
    expect(cards.previews, isEmpty);
    cards.dispose();
    chat.dispose();
    inbox.dispose();
  });
  test('batched reads cap requests at 50 and cover older shared messages',
      () async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final chat = ChatConversationController(10, inbox);
    for (var id = 1; id <= 101; id++) {
      chat.receivePersisted(sharedMessage(id));
    }
    final sharing = ShareFixture()
      ..resolve = (ids) async => ids
          .map((id) => SharedPostPreview(id, 80, true, 'Author', 'Text', null))
          .toList();
    final cards = ChatSharedPostsController(chat, sharing, PostsFixture())
      ..setActive(true);
    await flush();
    expect(sharing.batches.map((b) => b.length), [50, 50, 1]);
    expect(cards.previews.length, 101);
    cards.dispose();
    chat.dispose();
    inbox.dispose();
  });
  for (final width in [360.0, 430.0]) {
    testWidgets('share entry, real picker states and one recipient fit $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final inbox = ChatInboxController(ChatFixture())..bindSession(1);
      final friends = FriendsFixture()..fail = true;
      final picker = PostShareController(80, friends, inbox, ShareFixture());
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: PostShareSheet(controller: picker))));
      await tester.tap(find.text('Gửi qua tin nhắn'));
      await tester.pumpAndSettle();
      expect(find.text('Thử lại'), findsOneWidget);
      friends.fail = false;
      friends.empty = true;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có bạn bè để gửi bài viết.'), findsOneWidget);
      friends.empty = false;
      await picker.load();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-friend-2')));
      await tester.pump();
      expect(picker.selectedId, 2);
      await tester.enterText(find.byType(TextField), 'Không có');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy bạn bè phù hợp.'), findsOneWidget);
      expect(picker.selectedId, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      picker.dispose();
      inbox.dispose();
    });
  }
  testWidgets(
      'card removes text and author after denial and shows safe fallback',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SharedPostCard(preview: authorized))));
    expect(find.text('Tác giả'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SharedPostCard(preview: denied))));
    expect(find.text('Bài viết không còn khả dụng'), findsOneWidget);
    expect(find.text('Tác giả'), findsNothing);
    expect(find.text('Nội dung được phép'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });
  testWidgets(
      'shared Feed Detail Profile action opens picker and navigates only after confirmed send',
      (tester) async {
    final inbox = ChatInboxController(ChatFixture())..bindSession(1);
    final sharing = ShareFixture();
    const post = PostModel(
        id: 80,
        authorId: 1,
        authorDisplayName: 'A',
        authorEmail: '',
        text: 'Post',
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
    await tester.pumpWidget(PostShareScope(
        create: (id) =>
            PostShareController(id, FriendsFixture(), inbox, sharing),
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            onGenerateRoute: (settings) => MaterialPageRoute(
                builder: (_) =>
                    Scaffold(body: Text('Conversation ${settings.arguments}'))),
            home: Scaffold(
                body: PostInteractionBar(
                    post: post, onLike: () {}, onComment: () {})))));
    await tester.tap(find.byKey(const ValueKey('share-80')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi qua tin nhắn'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('share-friend-2')));
    await tester.pump();
    await tester.tap(find.text('Gửi bài viết'));
    await tester.pumpAndSettle();
    expect(sharing.keys.length, 1);
    expect(find.text('Conversation 10'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    inbox.dispose();
  });
  testWidgets(
      'shared card in narrow chat opens the source route and returns to the conversation',
      (tester) async {
    tester.view.physicalSize = const Size(360, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    const post = PostModel(
        id: 80,
        authorId: 1,
        authorDisplayName: 'A',
        authorEmail: '',
        text: 'Source post',
        likeCount: 0,
        commentCount: 0,
        isLiked: false);
    final repo = ChatFixture()
      ..history =
          (_) async => ChatMessageSlice([sharedMessage(1)], false, null);
    final inbox = ChatInboxController(repo)..bindSession(1);
    final chat = ChatConversationController(10, inbox);
    final posts = PostsFixture()..result = post;
    final cards = ChatSharedPostsController(chat, ShareFixture(), posts);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        onGenerateRoute: (settings) {
          expect(settings.name, '/post-detail');
          expect((settings.arguments as PostModel).id, 80);
          return MaterialPageRoute(
              builder: (_) => Scaffold(
                  appBar: AppBar(), body: const Text('Source detail')));
        },
        home: ChatConversationScreen(controller: chat, sharedPosts: cards)));
    await tester.pumpAndSettle();
    expect(find.text('Nội dung được phép'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Xem bài viết'));
    await tester.pumpAndSettle();
    expect(find.text('Source detail'), findsOneWidget);
    expect(posts.opens, 1);
    expect(cards.previews, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Nội dung được phép'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    inbox.dispose();
  });
}
