import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/user_search/data/repositories/user_search_api_repository.dart';
import 'package:cirvia_mobile/features/user_search/domain/models/user_search_model.dart';
import 'package:cirvia_mobile/features/user_search/domain/repositories/user_search_repository.dart';
import 'package:cirvia_mobile/features/user_search/presentation/controllers/user_search_controller.dart';
import 'package:cirvia_mobile/features/user_search/presentation/screens/user_search_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';

// Test-only fixtures; runtime always uses UserSearchApiRepository.
PaginatedResult<UserSearchModel> result(List<int> ids,
        {int page = 0, int pages = 1}) =>
    PaginatedResult(
      items: ids
          .map((id) => UserSearchModel(
              id: id, displayName: 'Tên $id', bio: 'Tiểu sử $id'))
          .toList(),
      totalElements: pages * 2,
      totalPages: pages,
      currentPage: page,
    );

class SearchRepositoryFixture implements UserSearchRepository {
  final calls = <(String, int)>[];
  Future<PaginatedResult<UserSearchModel>> Function(String, int) fetch =
      (_, __) async => result([]);
  @override
  Future<PaginatedResult<UserSearchModel>> searchUsers(String query,
      {int page = 0, int size = 20}) {
    calls.add((query, page));
    return fetch(query, page);
  }
}

void main() {
  testWidgets('debounces typing and skips empty/short queries', (tester) async {
    final repository = SearchRepositoryFixture();
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    controller.setQuery('A');
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.calls, isEmpty);
    controller.setQuery('An');
    await tester.pump(const Duration(milliseconds: 300));
    controller.setQuery('Anh');
    await tester.pump(const Duration(milliseconds: 399));
    expect(repository.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(repository.calls, [('Anh', 0)]);
    controller.setQuery('  Anh  ');
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.calls.length, 1);
    controller.setQuery('');
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.calls.length, 1);
    expect(controller.users, isEmpty);
  });

  test('ignores stale success and failure immediately when query changes',
      () async {
    final old = Completer<PaginatedResult<UserSearchModel>>();
    final repository = SearchRepositoryFixture()..fetch = (_, __) => old.future;
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    controller.setQuery('Old');
    final pending = controller.refresh();
    controller.setQuery('New');
    old.complete(result([1]));
    await pending;
    expect(controller.users, isEmpty);
    expect(controller.isLoading, isTrue);
    repository.fetch = (_, __) async => result([2]);
    await controller.refresh();
    expect(controller.users.single.id, 2);

    final failed = Completer<PaginatedResult<UserSearchModel>>();
    repository.fetch = (_, __) => failed.future;
    final pendingError = controller.refresh();
    controller.setQuery('Newest');
    failed.completeError(ApiException('Old failure'));
    await pendingError;
    expect(controller.error, isNull);
    expect(controller.users, isEmpty);
  });

  test('deduplicates pages, prevents duplicate load-more and stops at end',
      () async {
    final next = Completer<PaginatedResult<UserSearchModel>>();
    final repository = SearchRepositoryFixture()
      ..fetch = (_, page) =>
          page == 0 ? Future.value(result([1, 1, 2], pages: 2)) : next.future;
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    controller.setQuery('Name');
    await controller.refresh();
    final pending = controller.loadMore();
    await controller.loadMore();
    expect(repository.calls.length, 2);
    next.complete(result([2, 3], page: 1, pages: 2));
    await pending;
    expect(controller.users.map((u) => u.id), [1, 2, 3]);
    expect(controller.hasMore, isFalse);
    await controller.loadMore();
    expect(repository.calls.length, 2);
  });

  test(
      'refresh invalidates load-more and clear invalidates all pending responses',
      () async {
    final more = Completer<PaginatedResult<UserSearchModel>>();
    final repository = SearchRepositoryFixture()
      ..fetch = (_, page) =>
          page == 0 ? Future.value(result([1], pages: 2)) : more.future;
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    controller.setQuery('Name');
    await controller.refresh();
    final pending = controller.loadMore();
    repository.fetch = (_, __) async => result([10]);
    await controller.refresh();
    more.complete(result([2], page: 1, pages: 2));
    await pending;
    expect(controller.users.single.id, 10);

    final delayed = Completer<PaginatedResult<UserSearchModel>>();
    repository.fetch = (_, __) => delayed.future;
    final oldAccount = controller.refresh();
    controller.clear();
    delayed.complete(result([20]));
    await oldAccount;
    expect(controller.query, isEmpty);
    expect(controller.users, isEmpty);
    expect(controller.isLoading, isFalse);
  });

  test(
      'errors can be retried without skipping a page; dispose ignores response',
      () async {
    final repository = SearchRepositoryFixture()
      ..fetch = (_, __) async => throw ApiException('Mất kết nối');
    final controller = UserSearchController(repository);
    controller.setQuery('Name');
    await controller.refresh();
    expect(controller.error, 'Mất kết nối');
    repository.fetch = (_, __) async => result([1], pages: 2);
    await controller.refresh();
    expect(controller.error, isNull);
    repository.fetch = (_, __) async => throw ApiException('Mất mạng tải thêm');
    await controller.loadMore();
    expect(controller.moreError, 'Mất mạng tải thêm');
    expect(controller.users.single.id, 1);
    repository.fetch = (_, page) async => result([2], page: page, pages: 2);
    await controller.loadMore();
    expect(repository.calls.last.$2, 1);
    expect(controller.moreError, isNull);
    final delayed = Completer<PaginatedResult<UserSearchModel>>();
    repository.fetch = (_, __) => delayed.future;
    final pending = controller.refresh();
    controller.dispose();
    delayed.complete(result([3]));
    await pending; // Must not notify a disposed ChangeNotifier.
  });

  test('API repository encodes query and preserves public fields/page metadata',
      () async {
    final client = ApiClient(client: MockClient((request) async {
      expect(request.url.path, endsWith('/users/search'));
      expect(request.url.queryParameters['q'], 'An & %_! Nguyễn');
      expect(request.url.queryParameters['page'], '2');
      expect(request.headers['Authorization'], 'Bearer test-only-token');
      return http.Response(
          jsonEncode({
            'content': [
              {
                'id': 42,
                'displayName': 'Nguyễn An',
                'bio': null,
                'avatarId': null
              }
            ],
            'totalElements': 41,
            'totalPages': 3,
            'number': 2
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }))
      ..setAuthToken('test-only-token');
    final page = await UserSearchApiRepository(client)
        .searchUsers('An & %_! Nguyễn', page: 2);
    expect(page.items.single.displayName, 'Nguyễn An');
    expect(page.currentPage, 2);
    expect(page.totalElements, 41);
  });

  test('repository rejects missing metadata and forwards authentication errors',
      () async {
    final malformed = UserSearchApiRepository(ApiClient(
        client: MockClient((_) async => http.Response('{"content":[]}', 200))));
    await expectLater(
        malformed.searchUsers('Name'), throwsA(isA<ApiException>()));
    final denied = UserSearchApiRepository(ApiClient(
        client: MockClient((_) async =>
            http.Response('{"code":"FORBIDDEN","message":"Forbidden"}', 403))));
    await expectLater(
        denied.searchUsers('Name'),
        throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 403)));
  });

  testWidgets('search opens selected ID and back preserves query and results',
      (tester) async {
    final repository = SearchRepositoryFixture()
      ..fetch = (_, __) async => result([42]);
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    Object? selectedId;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: UserSearchScreen(controller: controller),
      onGenerateRoute: (settings) {
        selectedId = settings.arguments;
        return MaterialPageRoute<void>(
            builder: (_) =>
                Scaffold(appBar: AppBar(title: const Text('Hồ sơ kiểm thử'))));
      },
    ));
    expect(
        find.text('Nhập tên để tìm kiếm bạn bè trên Cirvia.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Nguyễn');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Tên 42'), findsOneWidget);
    await tester.tap(find.text('Tên 42'));
    await tester.pumpAndSettle();
    expect(selectedId, 42);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Nguyễn'), findsOneWidget);
    expect(find.text('Tên 42'), findsOneWidget);
    expect(repository.calls.length, 1);
    await tester.tap(find.byTooltip('Xóa tìm kiếm'));
    await tester.pumpAndSettle();
    expect(find.text('Tên 42'), findsNothing);
    expect(controller.query, isEmpty);
  });

  testWidgets('shows loading, error, retry, no-results and load-more states',
      (tester) async {
    final gate = Completer<PaginatedResult<UserSearchModel>>();
    final repository = SearchRepositoryFixture()
      ..fetch = (_, __) => gate.future;
    final controller = UserSearchController(repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: UserSearchScreen(controller: controller)));
    await tester.enterText(find.byType(TextField), 'An');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.completeError(ApiException('Không có mạng'));
    await tester.pumpAndSettle();
    expect(find.text('Không có mạng'), findsOneWidget);
    repository.fetch = (_, __) async => result([]);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Không tìm thấy người dùng phù hợp.'), findsOneWidget);
    repository.fetch = (_, page) async =>
        result(page == 0 ? [1, 2] : [2, 3], page: page, pages: 2);
    await tester.enterText(find.byType(TextField), 'Anh');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Xem thêm'));
    await tester.tap(find.text('Xem thêm'));
    await tester.pumpAndSettle();
    expect(controller.users.map((u) => u.id), [1, 2, 3]);
    expect(find.text('Xem thêm'), findsNothing);
  });
}
