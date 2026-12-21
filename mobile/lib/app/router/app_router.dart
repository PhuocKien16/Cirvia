import 'package:flutter/material.dart';
import 'dart:io';
import '../../features/appeals/presentation/screens/content_decisions_screen.dart';
import '../../features/appeals/presentation/controllers/content_workflow_controller.dart';
import '../../features/chat/data/native/android_voice_recorder.dart';
import '../../features/chat/presentation/controllers/chat_voice_controller.dart';
import '../../features/chat/presentation/screens/chat_inbox_screen.dart';
import '../../features/chat/presentation/screens/chat_conversation_screen.dart';
import '../../features/chat/presentation/controllers/chat_conversation_controller.dart';
import '../../features/chat/presentation/controllers/chat_media_controller.dart';
import '../../features/chat/presentation/controllers/chat_shared_posts_controller.dart';
import '../../features/chat/presentation/controllers/chat_story_replies_controller.dart';
import '../../features/stories/data/story_gallery.dart';
import '../../features/stories/domain/story_models.dart';
import '../../features/stories/presentation/controllers/story_composer_controller.dart';
import '../../features/stories/presentation/controllers/story_viewer_controller.dart';
import '../../features/stories/presentation/screens/story_composer_screen.dart';
import '../../features/stories/presentation/screens/story_viewer_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/controllers/registration_controller.dart';
import '../../features/auth/presentation/controllers/password_recovery_controller.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/controllers/change_password_controller.dart';
import '../../features/auth/presentation/screens/change_password_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/posts/domain/models/post_model.dart';
import '../../features/posts/presentation/screens/create_post_screen.dart';
import '../../features/posts/presentation/screens/edit_post_screen.dart';
import '../../features/posts/presentation/screens/post_detail_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../di/service_locator.dart';
import '../../features/profile/presentation/controllers/profile_controller.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/user_search/presentation/screens/user_search_screen.dart';
import '../../features/friend_requests/presentation/screens/friend_requests_screen.dart';
import '../../features/friends/presentation/screens/friends_screen.dart';
import '../../features/friends/presentation/controllers/friends_controller.dart';
import '../../features/notices/presentation/screens/notifications_screen.dart';
import '../../features/friend_requests/presentation/screens/incoming_request_screen.dart';
import '../../features/blocking/presentation/screens/blocked_users_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/presentation/screens/account_information_screen.dart';
import '../../features/settings/presentation/screens/current_session_screen.dart';
import '../../features/settings/presentation/screens/about_cirvia_screen.dart';

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final di = ServiceLocator();

    switch (settings.name) {
      case '/create-story':
        final storyComposer =
            StoryComposerController(di.storiesController, StoryGallery());
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => StoryComposerScreen(controller: storyComposer));
      case '/story-viewer':
        final args = settings.arguments;
        if (args is! StoryViewerArgs ||
            args.ids.isEmpty ||
            args.ids.length > 250 ||
            args.ids.any((id) => id < 1) ||
            args.initialIndex < 0 ||
            args.initialIndex >= args.ids.length) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Tin không hợp lệ.'))));
        }
        final storyViewer = StoryViewerController(di.storiesController, args,
            onMessage: (message) => di.chatInboxController
                .refreshConversation(message.conversationId));
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => StoryViewerScreen(controller: storyViewer));
      case '/chat':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                ChatInboxScreen(controller: di.chatInboxController));
      case '/chat-conversation':
        final conversationId = settings.arguments;
        if (conversationId is! int || conversationId < 1) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Cuộc trò chuyện không hợp lệ.'))));
        }
        final chat =
            ChatConversationController(conversationId, di.chatInboxController);
        final chatMedia = ChatMediaController(chat, di.chatRepository);
        final chatVoice = Platform.isAndroid
            ? ChatVoiceController(chatMedia, AndroidVoiceRecorder())
            : null;
        final chatSharedPosts = ChatSharedPostsController(
            chat, di.chatRepository, di.postRepository);
        final chatStoryReplies =
            ChatStoryRepliesController(chat, di.storyRepository);
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => ChatConversationScreen(
                voiceController: chatVoice,
                storyReplies: chatStoryReplies,
                controller: chat,
                mediaController: chatMedia,
                sharedPosts: chatSharedPosts));
      case '/login':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => LoginScreen(
              authController: di.authController,
              registrationVerified:
                  settings.arguments == 'registration-verified'),
        );
      case '/register':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => RegisterScreen(
              controller: RegistrationController(di.authRepository)),
        );
      case '/forgot-password':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => ForgotPasswordScreen(
                controller: PasswordRecoveryController(di.passwordRepository,
                    onPasswordReset: () =>
                        di.authController.completePasswordUpdate())));
      case '/settings':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => SettingsScreen(
                authController: di.authController,
                pushController: di.pushController));
      case '/change-password':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => ChangePasswordScreen(
                controller: ChangePasswordController(
                    di.passwordRepository, di.authController)));
      case '/account-information':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                AccountInformationScreen(authController: di.authController));
      case '/current-session':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                CurrentSessionScreen(authController: di.authController));
      case '/about-cirvia':
        return MaterialPageRoute(
            settings: settings, builder: (_) => const AboutCirviaScreen());
      case '/feed':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => FeedScreen(
            stories: di.storiesController,
            authController: di.authController,
            postController: di.postController,
            notificationController: di.notificationController,
          ),
        );
      case '/search':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => UserSearchScreen(controller: di.userSearchController),
        );
      case '/friend-requests':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) =>
              FriendRequestsScreen(controller: di.friendRequestController),
        );
      case '/content-decisions':
      case '/content-decision':
        final decisionId = settings.arguments;
        if (settings.name == '/content-decision' &&
            (decisionId is! int || decisionId < 1)) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Quyết định không hợp lệ.'))));
        }
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => ContentDecisionsScreen(
                controller:
                    OwnerDecisionController(di.contentWorkflowRepository),
                decisionId: settings.name == '/content-decision'
                    ? decisionId as int
                    : null));
      case '/notifications':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => NotificationsScreen(
                controller: di.notificationController,
                chatController: di.chatInboxController));
      case '/incoming-request':
        final target = settings.arguments;
        if (target is! (int, int) || target.$1 < 1 || target.$2 < 0) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Lời mời không hợp lệ.'))));
        }
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => IncomingRequestScreen(
                controller: di.friendRequestController,
                requestId: target.$1,
                requestVersion: target.$2));
      case '/friends':
        final owner = settings.arguments;
        if (owner != null && (owner is! int || owner < 1)) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Danh sách bạn bè không hợp lệ.'))));
        }
        final otherOwner =
            owner is int && owner != di.authController.currentUser?.id;
        final friendsController = otherOwner
            ? FriendsController(
                di.friendsRepository, di.friendRequestController,
                ownerId: owner)
            : di.friendsController;
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => FriendsScreen(
                controller: friendsController, disposeController: otherOwner));
      case '/blocked-users':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                BlockedUsersScreen(controller: di.blockingController));
      case '/create-post':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => CreatePostScreen(
            authController: di.authController,
            postController: di.postController,
          ),
        );
      case '/edit-post':
        final post = settings.arguments as PostModel;
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => EditPostScreen(
            post: post,
            authController: di.authController,
            postController: di.postController,
          ),
        );
      case '/post-detail':
      case '/comments': // Compatibility for older links; no standalone page.
        final args = settings.arguments;
        final post = args is PostModel
            ? args
            : (args as ({PostModel post, bool showComments})).post;
        final showComments = settings.name == '/comments' ||
            (args is ({PostModel post, bool showComments}) &&
                args.showComments);
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => PostDetailScreen(
            post: post,
            showComments: showComments,
            authController: di.authController,
            postController: di.postController,
            commentController: di.commentController,
          ),
        );
      case '/edit-profile':
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => EditProfileScreen(
                authController: di.authController,
                profileController: di.profileController));
      case '/public-profile':
        final userId = settings.arguments;
        if (userId is! int) {
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Scaffold(
                  body: Center(child: Text('Hồ sơ không hợp lệ.'))));
        }
        final publicProfileController = ProfileController(
            di.postRepository,
            di.profileRepository,
            userId,
            di.friendRequestController,
            di.savedPostsController);
        return MaterialPageRoute(
            settings: settings,
            builder: (_) => ProfileScreen(
                chatController: di.chatInboxController,
                blockingController: di.blockingController,
                friendsController: di.friendsController,
                notificationController: di.notificationController,
                friendRequestController: di.friendRequestController,
                authController: di.authController,
                profileController: publicProfileController,
                postController: di.postController));
      case '/profile':
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => ProfileScreen(
            chatController: di.chatInboxController,
            openedFromFeed: settings.arguments == 'feed-tab',
            blockingController: di.blockingController,
            friendsController: di.friendsController,
            notificationController: di.notificationController,
            friendRequestController: di.friendRequestController,
            authController: di.authController,
            profileController: di.profileController,
            postController: di.postController,
          ),
        );
      default:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => LoginScreen(authController: di.authController),
        );
    }
  }
}
