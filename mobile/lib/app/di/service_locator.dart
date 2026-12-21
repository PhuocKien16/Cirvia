import 'dart:async';
import '../../core/network/api_client.dart';
import '../../features/push/data/firebase_push_platform.dart';
import '../../features/push/data/push_api_repository.dart';
import '../../features/push/presentation/push_controller.dart';
import '../../features/appeals/data/content_workflow_api_repository.dart';
import '../../features/appeals/presentation/controllers/content_workflow_controller.dart';
import '../../features/stories/data/story_api_repository.dart';
import '../../features/stories/presentation/controllers/stories_controller.dart';
import '../../features/reactions/data/reaction_api_repository.dart';
import '../../features/reactions/presentation/reaction_controller.dart';
import 'package:flutter/painting.dart';
import '../../features/chat/data/repositories/chat_api_repository.dart';
import '../../features/chat/data/chat_realtime_client.dart';
import '../../features/chat/presentation/controllers/chat_inbox_controller.dart';
import '../../core/session/session_manager.dart';
import '../../features/auth/data/repositories/auth_api_repository.dart';
import '../../features/auth/data/repositories/password_api_repository.dart';
import '../../features/auth/domain/repositories/password_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/comments/data/repositories/comment_api_repository.dart';
import '../../features/comments/domain/repositories/comment_repository.dart';
import '../../features/comments/presentation/controllers/comment_controller.dart';
import '../../features/posts/data/repositories/post_api_repository.dart';
import '../../features/posts/domain/repositories/post_repository.dart';
import '../../features/posts/presentation/controllers/post_controller.dart';
import '../../features/posts/data/repositories/saved_post_api_repository.dart';
import '../../features/posts/presentation/controllers/saved_posts_controller.dart';
import '../../features/profile/data/repositories/profile_api_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../../features/profile/presentation/controllers/profile_controller.dart';
import '../../features/reports/data/repositories/report_api_repository.dart';
import '../../features/reports/domain/repositories/report_repository.dart';
import '../../features/reports/presentation/controllers/report_controller.dart';
import '../../features/user_search/data/repositories/user_search_api_repository.dart';
import '../../features/user_search/domain/repositories/user_search_repository.dart';
import '../../features/user_search/presentation/controllers/user_search_controller.dart';
import '../../features/friend_requests/data/repositories/friend_request_api_repository.dart';
import '../../features/friend_requests/domain/repositories/friend_request_repository.dart';
import '../../features/friend_requests/presentation/controllers/friend_request_controller.dart';
import '../../features/friends/data/repositories/friends_api_repository.dart';
import '../../features/friends/domain/repositories/friends_repository.dart';
import '../../features/friends/presentation/controllers/friends_controller.dart';
import '../../features/notices/data/repositories/friend_notification_api_repository.dart';
import '../../features/notices/presentation/controllers/friend_notification_controller.dart';
import '../../features/blocking/data/repositories/blocking_api_repository.dart';
import '../../features/blocking/presentation/controllers/blocking_controller.dart';

class ServiceLocator {
  static final ServiceLocator _instance = ServiceLocator._internal();
  factory ServiceLocator() => _instance;
  ServiceLocator._internal();

  late final ApiClient apiClient;
  late final PushApiRepository pushRepository;
  late final PushController pushController;
  late final SessionManager sessionManager;
  late final AuthRepository authRepository;
  late final PasswordRepository passwordRepository;
  late final AuthController authController;
  late final PostRepository postRepository;
  late final PostController postController;
  late final SavedPostsController savedPostsController;
  late final CommentRepository commentRepository;
  late final CommentController commentController;
  late final ProfileRepository profileRepository;
  late final ProfileController profileController;
  late final ReportRepository reportRepository;
  late final ReportController reportController;
  late final UserSearchRepository userSearchRepository;
  late final UserSearchController userSearchController;
  late final FriendRequestRepository friendRequestRepository;
  late final FriendRequestController friendRequestController;
  late final FriendsRepository friendsRepository;
  late final FriendsController friendsController;
  late final FriendNotificationController notificationController;
  late final ContentWorkflowApiRepository contentWorkflowRepository;
  late final ContentInboxController contentInboxController;
  late final BlockingController blockingController;
  late final ChatInboxController chatInboxController;
  late final ChatApiRepository chatRepository;
  late final StoryApiRepository storyRepository;
  late final StoriesController storiesController;
  late final ReactionController reactionController;
  int? _chatUserId;
  int _chatSessionRevision = -1;

  void initialize({ApiClient? client, SessionManager? sessions}) {
    apiClient = client ?? ApiClient();
    sessionManager = sessions ?? SessionManager();

    authRepository = AuthApiRepository(apiClient);
    passwordRepository = PasswordApiRepository(apiClient);
    authController = AuthController(
      authRepository: authRepository,
      sessionManager: sessionManager,
      apiClient: apiClient,
      onSessionCleared: clearUserData,
    );

    reactionController = ReactionController(ReactionApiRepository(apiClient));
    friendRequestRepository = FriendRequestApiRepository(apiClient);
    friendRequestController = FriendRequestController(friendRequestRepository);
    savedPostsController = SavedPostsController(
        SavedPostApiRepository(apiClient, reactions: reactionController),
        relationships: friendRequestController);
    postRepository =
        PostApiRepository(apiClient, reactions: reactionController);
    postController =
        PostController(postRepository, savedPosts: savedPostsController);

    commentRepository =
        CommentApiRepository(apiClient, reactions: reactionController);
    commentController = CommentController(commentRepository);

    profileRepository =
        ProfileApiRepository(apiClient, reactions: reactionController);
    profileController = ProfileController(postRepository, profileRepository,
        null, friendRequestController, savedPostsController);

    reportRepository = ReportApiRepository(apiClient);
    reportController = ReportController(reportRepository);

    userSearchRepository = UserSearchApiRepository(apiClient);
    userSearchController = UserSearchController(userSearchRepository,
        relationships: friendRequestController);
    blockingController = BlockingController(
        BlockingApiRepository(apiClient), friendRequestController);
    friendsRepository = FriendsApiRepository(apiClient);
    friendsController =
        FriendsController(friendsRepository, friendRequestController);
    contentWorkflowRepository = ContentWorkflowApiRepository(apiClient);
    pushRepository = PushApiRepository(apiClient);
    contentInboxController = ContentInboxController(contentWorkflowRepository,
        activity: pushRepository, posts: postRepository);
    notificationController = FriendNotificationController(
        FriendNotificationApiRepository(apiClient), friendRequestController,
        content: contentInboxController);
    chatRepository = ChatApiRepository(apiClient);
    storyRepository = StoryApiRepository(apiClient);
    storiesController = StoriesController(storyRepository);
    chatInboxController = ChatInboxController(chatRepository,
        realtime: ChatRealtimeClient(
            tokenProvider: apiClient.tokenForAuthenticatedTransport,
            verifySession: () async {
              await apiClient.get('/auth/me');
            }));
    pushController = PushController(
        platform: FirebasePushPlatform(),
        preferences: LocalPushPreferences(),
        repository: pushRepository,
        posts: postRepository,
        refreshInApp: () async {
          await Future.wait([
            chatInboxController.refresh(),
            notificationController.refresh(force: true),
            notificationController.loadCount(force: true),
            contentInboxController.refresh(),
            contentInboxController.refreshActivity()
          ]);
        });
    unawaited(pushController.initialize());
    authController.addListener(_syncChatSession);
  }

  void _syncChatSession() {
    final userId =
        authController.isAuthenticated ? authController.currentUser?.id : null;
    if (_chatUserId == userId &&
        _chatSessionRevision == apiClient.sessionRevision) {
      return;
    }
    _chatUserId = userId;
    pushController.bindSession(userId, apiClient.sessionRevision);
    contentInboxController.bindSession(userId);
    reactionController.bindSession(userId);
    _chatSessionRevision = apiClient.sessionRevision;
    chatInboxController.bindSession(userId);
    storiesController.bindSession(userId);
  }

  void clearUserData() {
    pushController.bindSession(null, apiClient.sessionRevision);
    _chatUserId = null;
    chatInboxController.clear();
    storiesController.clear();
    reactionController.clear();
    savedPostsController.clear();
    postController.clear();
    commentController.clear();
    profileController.clear();
    reportController.resetState();
    userSearchController.clear();
    blockingController.clear();
    notificationController.clear();
    contentInboxController.clear();
    friendRequestController.clear();
    friendsController.clear();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }
}
