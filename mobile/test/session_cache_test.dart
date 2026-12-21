import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/app/di/service_locator.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/core/session/secure_session_storage.dart';
import 'package:cirvia_mobile/features/comments/domain/models/comment_model.dart';
import 'package:cirvia_mobile/features/comments/presentation/controllers/comment_controller.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_model.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_reason.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_target_type.dart';
import 'package:cirvia_mobile/features/reports/presentation/controllers/report_controller.dart';
import 'package:cirvia_mobile/features/friend_requests/domain/models/friend_request_model.dart';
import 'comment_controller_test.dart' show FakeCommentRepository;
import 'report_controller_test.dart' show FakeReportRepository;
import 'support/auth_session_fixture.dart';

const oldComment = CommentModel(
    id: 1,
    postId: 10,
    authorId: 1,
    authorDisplayName: 'A',
    text: 'Private A',
    isAuthor: true);

class PendingComments extends FakeCommentRepository {
  final read = Completer<List<CommentModel>>();
  final write = Completer<CommentModel>();
  @override
  Future<List<CommentModel>> getComments(int postId) => read.future;
  @override
  Future<CommentModel> createComment(
          {required int postId, required String text, int? parentCommentId}) =>
      write.future;
}

class PendingReport extends FakeReportRepository {
  final write = Completer<ReportModel>();
  @override
  Future<ReportModel> submitReport(
          {required ReportTargetType targetType,
          required int targetId,
          required ReportReason reason,
          String? detail}) =>
      write.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('late comment reads and writes cannot repopulate a cleared account',
      () async {
    final repository = PendingComments();
    final comments = CommentController(repository);
    addTearDown(comments.dispose);
    final read = comments.loadComments(10);
    final write = comments.addComment(postId: 10, text: 'Pending A');
    comments.clear();
    repository.read.complete([oldComment]);
    repository.write.complete(oldComment);
    await read;
    expect(await write, isNull);
    expect(comments.comments, isEmpty);
    expect(comments.isLoading, isFalse);
    expect(comments.isSubmitting, isFalse);
    expect(comments.errorMessage, isNull);
  });

  test('late comment/report errors cannot attach to the next account',
      () async {
    final repository = PendingComments();
    final comments = CommentController(repository);
    final reportRepo = PendingReport();
    final reports = ReportController(reportRepo);
    addTearDown(() {
      comments.dispose();
      reports.dispose();
    });
    final read = comments.loadComments(10);
    final report = reports.submitReport(
        targetType: ReportTargetType.post,
        targetId: 10,
        reason: ReportReason.spam);
    comments.clear();
    reports.resetState();
    repository.read.completeError(StateError('A network error'));
    reportRepo.write.completeError(StateError('A report error'));
    await read;
    expect(await report, isNull);
    expect(comments.errorMessage, isNull);
    expect(reports.errorMessage, isNull);
    expect(reports.isSubmitting, isFalse);
  });

  test(
      'real composition root clears A caches and B gets only its own feed, profile and save state',
      () async {
    final server = AuthTestServer();
    server.intercept = (request) async {
      final path = request.url.path;
      if (path.contains('/auth/')) return null;
      final token =
          request.headers['Authorization']?.replaceFirst('Bearer ', '');
      final viewer = server.tokens[token] ?? 0;
      final ownPost = {
        'id': viewer * 10,
        'authorId': viewer,
        'authorDisplayName': viewer == 1 ? 'A' : 'B',
        'text': 'Post $viewer',
        'likeCount': viewer == 1 ? 9 : 1,
        'commentCount': 1,
        'isLiked': viewer == 1,
        'isSaved': viewer == 1,
        'canSave': true
      };
      Map<String, dynamic> page(List<dynamic> items, {int? totalFriends}) => {
            'content': items,
            'totalElements': items.length,
            'totalPages': items.isEmpty ? 0 : 1,
            'number': 0,
            if (totalFriends != null) 'totalFriends': totalFriends,
          };
      Object data;
      if (path == '/api/v1/friends/notifications/unread-count') {
        data = {'unreadCount': viewer == 1 ? 4 : 0};
      } else if (path == '/api/v1/notifications/content/unread-count' ||
          path == '/api/v1/notifications/activity/unread-count') {
        // Existing T31.9/T31.10 inbox contracts: no content/activity in this fixture.
        data = {'unreadCount': 0};
      } else if (path == '/api/v1/friends') {
        data = page([], totalFriends: viewer == 1 ? 8 : 0);
      } else if (path == '/api/v1/posts/saved') {
        data = page(viewer == 1 ? [ownPost] : []);
      } else if (path.endsWith('/comments')) {
        data = [
          {
            'id': 1,
            'postId': viewer * 10,
            'authorId': viewer,
            'authorDisplayName': 'A',
            'text': 'Comment $viewer',
            'isAuthor': true
          }
        ];
      } else if (path == '/api/v1/posts' || path == '/api/v1/posts/me') {
        data = page([ownPost]);
      } else if (path == '/api/v1/users/$viewer') {
        data = {
          'id': viewer,
          'displayName': viewer == 1 ? 'A' : 'B',
          'totalPostCount': 1,
          'friendsCount': viewer == 1 ? 8 : 0
        };
      } else {
        data = page([]);
      }
      return http.Response(jsonEncode(data), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    };
    final storage = InMemorySessionStorage();
    final di = ServiceLocator()
      ..initialize(
          client: ApiClient(client: MockClient(server.send)),
          sessions: SessionManager(storage: storage));
    expect(await di.authController.login('a@cirvia.test', 'fixture'), isTrue);
    await Future.wait([
      di.postController.loadFeed(),
      di.profileController.loadProfilePosts(currentUserId: 1),
      di.savedPostsController.refresh(),
      di.commentController.loadComments(10),
      di.friendsController.loadCount(),
      di.notificationController.loadCount(),
    ]);
    await di.friendRequestController.updateFriendship(
        2,
        () async => const RelationshipModel(
            userId: 2, state: RelationshipState.friends));
    expect(di.postController.posts.single.likeCount, 9);
    expect(di.profileController.myPosts.single.authorId, 1);
    expect(di.commentController.comments, isNotEmpty);
    expect(di.savedPostsController.items, isNotEmpty);
    expect(di.notificationController.unreadCount, 4);
    expect(di.friendsController.totalFriends, 8);
    di.profileController.showSaved = true;
    di.profileController.scrollOffset = 720;
    await di.authController.logout();
    expect(di.postController.posts, isEmpty);
    expect(di.profileController.myPosts, isEmpty);
    expect(di.profileController.showSaved, isFalse);
    expect(di.profileController.scrollOffset, 0);
    expect(di.commentController.comments, isEmpty);
    expect(di.savedPostsController.items, isEmpty);
    expect(di.savedPostsController.totalElements, isNull);
    expect(di.notificationController.unreadCount, isNull);
    expect(di.friendsController.totalFriends, isNull);
    expect(di.friendRequestController.relationshipFor(2), isNull);
    expect(di.userSearchController.users, isEmpty);
    expect(di.blockingController.items, isEmpty);
    expect(di.reportController.errorMessage, isNull);
    expect(await di.authController.login('b@cirvia.test', 'fixture'), isTrue);
    await Future.wait([
      di.postController.loadFeed(),
      di.profileController.loadProfilePosts(currentUserId: 2),
      di.savedPostsController.refresh(),
      di.notificationController.loadCount(),
      di.friendsController.loadCount(),
    ]);
    expect(di.authController.currentUser?.email, 'b@cirvia.test');
    expect(di.postController.posts.single.authorId, 2);
    expect(di.postController.posts.single.likeCount, 1);
    expect(di.postController.posts.single.isLiked, isFalse);
    expect(
        di.savedPostsController
            .stateFor(di.postController.posts.single)
            .isSaved,
        isFalse);
    expect(di.profileController.myPosts.single.authorId, 2);
    expect(di.profileController.showSaved, isFalse);
    expect(di.profileController.scrollOffset, 0);
    expect(di.savedPostsController.items, isEmpty);
    expect(di.notificationController.unreadCount, 0);
    expect(di.friendsController.totalFriends, 0);
  });
}
