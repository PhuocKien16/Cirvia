import '../../core/network/api_client.dart';
import '../../core/session/session_manager.dart';
import '../../features/auth/data/repositories/auth_api_repository.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/comments/data/repositories/comment_api_repository.dart';
import '../../features/comments/domain/repositories/comment_repository.dart';
import '../../features/comments/presentation/controllers/comment_controller.dart';
import '../../features/posts/data/repositories/post_api_repository.dart';
import '../../features/posts/domain/repositories/post_repository.dart';
import '../../features/posts/presentation/controllers/post_controller.dart';
import '../../features/profile/presentation/controllers/profile_controller.dart';

class ServiceLocator {
  static final ServiceLocator _instance = ServiceLocator._internal();
  factory ServiceLocator() => _instance;
  ServiceLocator._internal();

  late final ApiClient apiClient;
  late final SessionManager sessionManager;
  late final AuthRepository authRepository;
  late final AuthController authController;
  late final PostRepository postRepository;
  late final PostController postController;
  late final CommentRepository commentRepository;
  late final CommentController commentController;
  late final ProfileController profileController;

  void initialize() {
    apiClient = ApiClient();
    sessionManager = SessionManager();

    authRepository = AuthApiRepository(apiClient);
    authController = AuthController(
      authRepository: authRepository,
      sessionManager: sessionManager,
      apiClient: apiClient,
    );

    postRepository = PostApiRepository(apiClient);
    postController = PostController(postRepository);

    commentRepository = CommentApiRepository(apiClient);
    commentController = CommentController(commentRepository);

    profileController = ProfileController(postRepository);
  }
}
