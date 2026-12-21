import 'package:flutter/material.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/post_controller.dart';
import '../widgets/post_composer.dart';

class CreatePostScreen extends StatelessWidget {
  final AuthController authController;
  final PostController postController;
  const CreatePostScreen(
      {super.key, required this.authController, required this.postController});
  @override
  Widget build(BuildContext context) => PostComposer(
      authController: authController, postController: postController);
}
