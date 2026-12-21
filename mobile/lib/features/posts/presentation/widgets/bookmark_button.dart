import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../domain/models/post_model.dart';
import '../controllers/saved_posts_controller.dart';
import 'post_action_button.dart';

class BookmarkButton extends StatelessWidget {
  final PostModel post;
  final SavedPostsController controller;
  const BookmarkButton(
      {super.key, required this.post, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.stateFor(post);
        final busy = controller.isBusy(post.id);
        final available = state.canSave && !post.isHidden;
        return PostActionButton(
          key: ValueKey('bookmark-${post.id}'),
          icon: state.isSaved ? CirviaIcons.bookmarkFill : CirviaIcons.bookmark,
          label: 'Lưu',
          active: available && state.isSaved,
          loading: busy,
          tooltip: !available
              ? 'Không thể lưu bài viết này'
              : state.isSaved
                  ? 'Bỏ lưu bài viết'
                  : 'Lưu bài viết',
          onTap: busy || !available
              ? null
              : () async {
                  final session = controller.session;
                  final success = await controller.toggle(post);
                  if (!success &&
                      context.mounted &&
                      session == controller.session) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(controller.errorFor(post.id) ??
                            'Không thể cập nhật bài đã lưu. Vui lòng thử lại.')));
                  }
                },
        );
      });
}
