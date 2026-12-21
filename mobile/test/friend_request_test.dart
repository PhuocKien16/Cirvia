import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/repositories/friend_request_repository.dart';
import 'package:cirvia_mobile/features/friend_requests/data/repositories/friend_request_api_repository.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/widgets/relationship_actions.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/screens/friend_requests_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';

// Controlled fixtures only for unit/widget tests; runtime DI always uses the real API repository.
RelationshipModel relation(RelationshipState state,
        {int userId = 2, int version = 4}) =>
    RelationshipModel(
        userId: userId,
        state: state,
        requestId: state == RelationshipState.requestSent ||
                state == RelationshipState.requestReceived
            ? 10
            : null,
        version: state == RelationshipState.requestSent ||
                state == RelationshipState.requestReceived
            ? version
            : null);
FriendRequestModel request(int id, {bool incoming = true}) =>
    FriendRequestModel(
        id: id,
        version: 4,
        requester: UserSearchModel(
            id: incoming ? 2 : 1, displayName: incoming ? 'Người gửi' : 'Tôi'),
        addressee: UserSearchModel(
            id: incoming ? 1 : 2, displayName: incoming ? 'Tôi' : 'Người nhận'),
        createdAt: DateTime.utc(2026, 11, 11),
        updatedAt: DateTime.utc(2026, 11, 11));
PaginatedResult<FriendRequestModel> page(List<int> ids,
        {bool incoming = true, int number = 0, int pages = 1}) =>
    PaginatedResult(
        items: ids.map((id) => request(id, incoming: incoming)).toList(),
        totalElements: pages * 2,
        totalPages: pages,
        currentPage: number);

class RequestsFixture implements FriendRequestRepository {
  Future<FriendRequestModel> Function(int) detail = (id) async => request(id);
  @override
  Future<FriendRequestModel> getIncomingRequest(int requestId) =>
      detail(requestId);
  int sends = 0;
  int reads = 0;
  final listCalls = <(bool, int)>[];
  final actions = <(int, int, FriendRequestAction)>[];
  Future<RelationshipModel> Function(int) read =
      (_) async => relation(RelationshipState.notFriends);
  Future<RelationshipModel> Function(int) send =
      (_) async => relation(RelationshipState.requestSent);
  Future<RelationshipModel> Function(int, int, FriendRequestAction) respondTo =
      (_, __, ___) async => relation(RelationshipState.notFriends);
  Future<PaginatedResult<FriendRequestModel>> Function(bool, int) list =
      (_, __) async => page([]);
  @override
  Future<RelationshipModel> getRelationship(int userId) {
    reads++;
    return read(userId);
  }

  @override
  Future<RelationshipModel> sendRequest(int receiverId) {
    sends++;
    return send(receiverId);
  }

  @override
  Future<RelationshipModel> respond(
      int requestId, int version, FriendRequestAction action) {
    actions.add((requestId, version, action));
    return respondTo(requestId, version, action);
  }

  @override
  Future<PaginatedResult<FriendRequestModel>> getRequests(
      {required bool incoming, int page = 0, int size = 20}) {
    listCalls.add((incoming, page));
    return list(incoming, page);
  }
}

void main() {
  test(
      'waits for confirmation, prevents rapid duplicate send and refreshes both lists',
      () async {
    final gate = Completer<RelationshipModel>();
    final repo = RequestsFixture()..send = (_) => gate.future;
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRelationship(2);
    final sending = controller.send(2);
    expect(controller.relationshipFor(2)!.state, RelationshipState.notFriends);
    expect(controller.isBusy(2), isTrue);
    expect(await controller.send(2), isFalse);
    expect(repo.sends, 1);
    gate.complete(relation(RelationshipState.requestSent));
    expect(await sending, isTrue);
    expect(controller.relationshipFor(2)!.state, RelationshipState.requestSent);
    expect(controller.isBusy(2), isFalse);
    expect(repo.listCalls.toSet(), {(true, 0), (false, 0)});
  });

  test('failed actions preserve pending rows and confirmed state', () async {
    final repo = RequestsFixture();
    repo.read = (_) async => relation(RelationshipState.requestReceived);
    repo.list = (incoming, _) async => page(incoming ? [10] : []);
    repo.respondTo = (_, __, ___) async =>
        throw ApiException('Không được phép', statusCode: 403);
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRelationship(2);
    await controller.refreshLists();
    expect(
        await controller.respond(
            userId: 2,
            requestId: 10,
            version: 4,
            action: FriendRequestAction.accept),
        isFalse);
    expect(controller.relationshipFor(2)!.state,
        RelationshipState.requestReceived);
    expect(controller.incoming.items.single.id, 10);
    expect(controller.errorFor(2), 'Không được phép');
  });

  test(
      '409 reloads authoritative relationship and both lists without claiming success',
      () async {
    final repo = RequestsFixture();
    repo.read = (_) async => relation(RelationshipState.requestReceived);
    repo.respondTo =
        (_, __, ___) async => throw ApiException('Changed', statusCode: 409);
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRelationship(2);
    repo.read = (_) async => relation(RelationshipState.friends);
    expect(
        await controller.respond(
            userId: 2,
            requestId: 10,
            version: 4,
            action: FriendRequestAction.reject),
        isFalse);
    expect(controller.relationshipFor(2)!.state, RelationshipState.friends);
    expect(controller.errorFor(2), contains('đã thay đổi'));
    expect(repo.reads, 2);
    expect(repo.listCalls.toSet(), {(true, 0), (false, 0)});
  });

  test('failed 409 reload removes stale action state until a successful retry',
      () async {
    final repo = RequestsFixture()
      ..respondTo =
          (_, __, ___) async => throw ApiException('Changed', statusCode: 409);
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRelationship(2);
    repo.read =
        (_) async => throw ApiException('Offline', code: 'NETWORK_ERROR');
    await controller.respond(
        userId: 2,
        requestId: 10,
        version: 4,
        action: FriendRequestAction.cancel);
    expect(controller.relationshipFor(2), isNull);
    expect(controller.errorFor(2), contains('Chưa tải được'));
    repo.read = (_) async => relation(RelationshipState.notFriends);
    await controller.loadRelationship(2);
    expect(controller.errorFor(2), isNull);
    expect(controller.relationshipFor(2)!.state, RelationshipState.notFriends);
  });

  test(
      'pagination deduplicates IDs and retries the failed page without duplicate calls',
      () async {
    final delayed = Completer<PaginatedResult<FriendRequestModel>>();
    final repo = RequestsFixture()
      ..list = (_, n) =>
          n == 0 ? Future.value(page([1, 2], pages: 2)) : delayed.future;
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRequests(incoming: true);
    final more = controller.loadRequests(incoming: true, refresh: false);
    await controller.loadRequests(incoming: true, refresh: false);
    expect(repo.listCalls.length, 2);
    delayed.completeError(ApiException('Offline'));
    await more;
    expect(controller.incoming.moreError, 'Offline');
    expect(controller.incoming.items.map((r) => r.id), [1, 2]);
    repo.list = (_, n) async => page([2, 3], number: n, pages: 2);
    await controller.loadRequests(incoming: true, refresh: false);
    expect(repo.listCalls.last, (true, 1));
    expect(controller.incoming.items.map((r) => r.id), [1, 2, 3]);
    expect(controller.incoming.hasMore, isFalse);
    expect(controller.incoming.moreError, isNull);
  });

  test(
      'refresh invalidates pending load-more and mutation invalidates old lists',
      () async {
    final oldMore = Completer<PaginatedResult<FriendRequestModel>>();
    final repo = RequestsFixture()
      ..list =
          (_, n) => n == 0 ? Future.value(page([1], pages: 2)) : oldMore.future;
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await controller.loadRequests(incoming: true);
    final more = controller.loadRequests(incoming: true, refresh: false);
    repo.list = (_, __) async => page([20]);
    await controller.loadRequests(incoming: true);
    oldMore.complete(page([2], number: 1, pages: 2));
    await more;
    expect(controller.incoming.items.single.id, 20);
    final oldList = Completer<PaginatedResult<FriendRequestModel>>();
    repo.list = (_, __) => oldList.future;
    final refresh = controller.loadRequests(incoming: true);
    repo.list = (_, __) async => page([]);
    await controller.respond(
        userId: 2,
        requestId: 20,
        version: 4,
        action: FriendRequestAction.accept);
    oldList.complete(page([20]));
    await refresh;
    expect(controller.incoming.items, isEmpty);
  });

  test(
      'logout ignores old relationship, list and mutation responses from previous session',
      () async {
    final oldRead = Completer<RelationshipModel>();
    final oldSend = Completer<RelationshipModel>();
    final oldList = Completer<PaginatedResult<FriendRequestModel>>();
    final repo = RequestsFixture();
    repo.read = (_) => oldRead.future;
    repo.send = (_) => oldSend.future;
    repo.list = (_, __) => oldList.future;
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    final read = controller.loadRelationship(3);
    final send = controller.send(2);
    final list = controller.loadRequests(incoming: true);
    controller.clear();
    oldRead.complete(relation(RelationshipState.friends, userId: 3));
    oldSend.complete(relation(RelationshipState.requestSent));
    oldList.complete(page([10]));
    await Future.wait([read, list]);
    expect(await send, isFalse);
    expect(controller.relationshipFor(2), isNull);
    expect(controller.relationshipFor(3), isNull);
    expect(controller.incoming.items, isEmpty);
    expect(controller.isBusy(2), isFalse);
  });

  test(
      'dispose ignores outstanding responses and mismatched relationship IDs are rejected',
      () async {
    final repo = RequestsFixture()
      ..read = (_) async => relation(RelationshipState.friends, userId: 99);
    final controller = FriendRequestController(repo);
    await controller.loadRelationship(2);
    expect(controller.relationshipFor(2), isNull);
    expect(controller.errorFor(2), contains('không khớp'));
    final gate = Completer<RelationshipModel>();
    repo.send = (_) => gate.future;
    final pending = controller.send(2);
    controller.dispose();
    gate.complete(relation(RelationshipState.requestSent));
    expect(await pending, isFalse);
  });

  test(
      'API mapping uses JWT identity and sends only receiver/version with correct verbs',
      () async {
    final seen = <String>[];
    final api = ApiClient(client: MockClient((req) async {
      seen.add('${req.method} ${req.url.path}');
      expect(req.headers['Authorization'], 'Bearer test-only-token');
      if (req.method == 'POST' && req.url.path.endsWith('/requests')) {
        expect(jsonDecode(req.body), {'receiverId': 2});
      } else if (req.method == 'POST') {
        expect(jsonDecode(req.body), {'version': 4});
      } else if (req.method == 'DELETE') {
        expect(req.url.queryParameters['version'], '4');
      }
      return http.Response(
          jsonEncode({
            'userId': 2,
            'state': 'NOT_FRIENDS',
            'requestId': null,
            'version': null
          }),
          200);
    }))
      ..setAuthToken('test-only-token');
    final repo = FriendRequestApiRepository(api);
    await repo.getRelationship(2);
    await repo.sendRequest(2);
    for (final action in FriendRequestAction.values) {
      await repo.respond(10, 4, action);
    }
    expect(seen, [
      'GET /api/v1/friends/relationship/2',
      'POST /api/v1/friends/requests',
      'POST /api/v1/friends/requests/10/accept',
      'POST /api/v1/friends/requests/10/reject',
      'DELETE /api/v1/friends/requests/10',
    ]);
  });

  test(
      'API rejects unknown/pending-without-version states and malformed pagination',
      () async {
    for (final payload in [
      {'userId': 2, 'state': 'UNKNOWN'},
      {'userId': 2, 'state': 'REQUEST_SENT', 'requestId': 10},
      {'content': []},
    ]) {
      final repo = FriendRequestApiRepository(ApiClient(
          client: MockClient(
              (_) async => http.Response(jsonEncode(payload), 200))));
      if (payload.containsKey('content')) {
        await expectLater(
            repo.getRequests(incoming: true), throwsA(isA<ApiException>()));
      } else {
        await expectLater(
            repo.getRelationship(2), throwsA(isA<ApiException>()));
      }
    }
  });

  test(
      'API list keeps server metadata, real timestamps and public user mapping',
      () async {
    final repo =
        FriendRequestApiRepository(ApiClient(client: MockClient((req) async {
      expect(req.url.path, '/api/v1/friends/requests/outgoing');
      expect(req.url.queryParameters, {'page': '2', 'size': '20'});
      return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 10,
                'version': 4,
                'status': 'PENDING',
                'requester': {
                  'id': 1,
                  'displayName': 'A',
                  'bio': null,
                  'avatarId': null
                },
                'addressee': {
                  'id': 2,
                  'displayName': 'B',
                  'bio': null,
                  'avatarId': '/uploads/b.png'
                },
                'createdAt': '2026-11-11T01:00:00Z',
                'updatedAt': '2026-11-11T02:00:00Z',
                'respondedAt': null,
              }
            ],
            'totalElements': 41,
            'totalPages': 3,
            'number': 2,
          }),
          200);
    })));
    final result = await repo.getRequests(incoming: false, page: 2);
    expect(result.currentPage, 2);
    expect(result.totalElements, 41);
    expect(result.items.single.version, 4);
    expect(result.items.single.addressee.avatarId, '/uploads/b.png');
    expect(result.items.single.updatedAt, DateTime.utc(2026, 11, 11, 2));
  });

  testWidgets(
      'profile actions wait for confirmation, send once and allow cancellation',
      (tester) async {
    final gate = Completer<RelationshipModel>();
    final repo = RequestsFixture()..send = (_) => gate.future;
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: RelationshipActions(userId: 2, controller: controller))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kết bạn'));
    await tester.pump();
    expect(repo.sends, 1);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(find.text('Đã gửi lời mời'), findsNothing);
    gate.complete(relation(RelationshipState.requestSent));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã gửi lời mời'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy lời mời'));
    await tester.pumpAndSettle();
    expect(repo.actions.single, (10, 4, FriendRequestAction.cancel));
    expect(find.text('Kết bạn'), findsOneWidget);
  });

  testWidgets(
      'received profile invitation can be accepted without an unfriend action',
      (tester) async {
    final repo = RequestsFixture();
    repo.read = (_) async => relation(RelationshipState.requestReceived);
    repo.respondTo = (_, __, ___) async => relation(RelationshipState.friends);
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: RelationshipActions(userId: 2, controller: controller))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phản hồi lời mời'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chấp nhận'));
    await tester.pumpAndSettle();
    expect(repo.actions.single.$3, FriendRequestAction.accept);
    expect(find.text('Bạn bè'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull);
    expect(find.text('Hủy kết bạn'), findsNothing);
  });

  testWidgets(
      'incoming/outgoing cards refresh after reject/cancel and show empty states',
      (tester) async {
    bool rejected = false, canceled = false;
    final repo = RequestsFixture();
    repo.list = (incoming, _) async =>
        page((incoming ? rejected : canceled) ? [] : [10], incoming: incoming);
    repo.respondTo = (_, __, action) async {
      if (action == FriendRequestAction.reject) rejected = true;
      if (action == FriendRequestAction.cancel) canceled = true;
      return relation(RelationshipState.notFriends);
    };
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: FriendRequestsScreen(controller: controller)));
    await tester.pumpAndSettle();
    expect(find.text('Người gửi'), findsOneWidget);
    await tester.tap(find.text('Từ chối'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa có lời mời kết bạn nào.'), findsOneWidget);
    expect(find.text('Đã từ chối lời mời.'), findsOneWidget);
    await tester.tap(find.text('Đã gửi'));
    await tester.pumpAndSettle();
    expect(find.text('Người nhận'), findsOneWidget);
    expect(find.text('Đang chờ phản hồi'), findsOneWidget);
    await tester.tap(find.text('Hủy lời mời'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa gửi lời mời kết bạn nào.'), findsOneWidget);
    expect(repo.actions.map((a) => a.$3),
        [FriendRequestAction.reject, FriendRequestAction.cancel]);
  });

  testWidgets(
      'request screen shows errors and retries with actual controller state',
      (tester) async {
    final repo = RequestsFixture()
      ..list = (_, __) async => throw ApiException('Không có mạng');
    final controller = FriendRequestController(repo);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: FriendRequestsScreen(controller: controller)));
    await tester.pumpAndSettle();
    expect(find.text('Không có mạng'), findsOneWidget);
    repo.list = (_, __) async => page([]);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Không có mạng'), findsNothing);
    expect(find.text('Bạn chưa có lời mời kết bạn nào.'), findsOneWidget);
  });
}
