import 'package:flutter/material.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/comments/presentation/screens/comments_screen.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/posts/domain/models/post_model.dart';
import '../../features/posts/presentation/screens/create_post_screen.dart';
import '../../features/posts/presentation/screens/edit_post_screen.dart';
import '../../features/posts/presentation/screens/post_detail_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../di/service_locator.dart';

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final di = ServiceLocator();

    switch (settings.name) {
      case '/login':
        return MaterialPageRoute(
          builder: (_) => LoginScreen(authController: di.authController),
        );
      case '/register':
        return MaterialPageRoute(
          builder: (_) => RegisterScreen(authController: di.authController),
        );
      case '/feed':
        return MaterialPageRoute(
          builder: (_) => FeedScreen(
            authController: di.authController,
            postController: di.postController,
          ),
        );
      case '/create-post':
        return MaterialPageRoute(
          builder: (_) => CreatePostScreen(
            authController: di.authController,
            postController: di.postController,
          ),
        );
      case '/edit-post':
        final post = settings.arguments as PostModel;
        return MaterialPageRoute(
          builder: (_) => EditPostScreen(
            post: post,
            authController: di.authController,
            postController: di.postController,
          ),
        );
      case '/post-detail':
        final post = settings.arguments as PostModel;
        return MaterialPageRoute(
          builder: (_) => PostDetailScreen(
            post: post,
            authController: di.authController,
            postController: di.postController,
            commentController: di.commentController,
          ),
        );
      case '/comments':
        final post = settings.arguments as PostModel;
        return MaterialPageRoute(
          builder: (_) => CommentsScreen(
            post: post,
            authController: di.authController,
            commentController: di.commentController,
          ),
        );
      case '/profile':
        return MaterialPageRoute(
          builder: (_) => ProfileScreen(
            authController: di.authController,
            profileController: di.profileController,
            postController: di.postController,
          ),
        );
      default:
        return MaterialPageRoute(
          builder: (_) => LoginScreen(authController: di.authController),
        );
    }
  }
}
