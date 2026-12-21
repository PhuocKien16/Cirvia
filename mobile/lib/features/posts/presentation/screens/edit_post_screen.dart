import 'package:flutter/material.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/models/post_model.dart';
import '../controllers/post_controller.dart';
import '../widgets/post_composer.dart';

class EditPostScreen extends StatelessWidget {
  final PostModel post;
  final AuthController authController;
  final PostController postController;
  const EditPostScreen(
      {super.key,
      required this.post,
      required this.authController,
      required this.postController});
  @override
  Widget build(BuildContext context) => PostComposer(
      post: post,
      authController: authController,
      postController: postController);
}
