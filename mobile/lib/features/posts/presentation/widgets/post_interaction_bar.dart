import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../domain/models/post_model.dart';
import '../controllers/saved_posts_controller.dart';
import 'bookmark_button.dart';
import 'post_action_button.dart';
import '../../../chat/presentation/widgets/post_share_scope.dart';
import '../../../chat/presentation/widgets/post_share_sheet.dart';
import '../../../reactions/domain/reaction.dart';
import '../../../reactions/presentation/reaction_scope.dart';
import '../../../reactions/presentation/reaction_widgets.dart';

class PostInteractionBar extends StatelessWidget {
  final PostModel post;
  final VoidCallback onLike, onComment;
  final SavedPostsController? savedPosts;
  const PostInteractionBar(
      {super.key,
      required this.post,
      required this.onLike,
      required this.onComment,
      this.savedPosts});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: ReactionScope.maybeOf(context) != null
                ? ReactionButton(
                    key: ValueKey('like-${post.id}'),
                    target: ReactionTarget(post.id),
                    initial: post.reactionSummary)
                : PostActionButton(
                    key: ValueKey('like-${post.id}'),
                    icon:
                        post.isLiked ? CirviaIcons.likeFill : CirviaIcons.like,
                    label: 'Thích',
                    onTap: post.isHidden ? null : onLike,
                    active: post.isLiked,
                  ),
          ),
          Expanded(
            child: PostActionButton(
              key: ValueKey('comment-${post.id}'),
              icon: CirviaIcons.comment,
              label: 'Bình luận',
              onTap: post.isHidden ? null : onComment,
            ),
          ),
          Expanded(
            child: savedPosts == null
                ? const PostActionButton(
                    icon: CirviaIcons.bookmark,
                    label: 'Lưu',
                    tooltip: 'Lưu bài viết chưa khả dụng',
                  )
                : BookmarkButton(post: post, controller: savedPosts!),
          ),
          Expanded(
            child: PostActionButton(
              key: ValueKey('share-${post.id}'),
              icon: CirviaIcons.share,
              label: 'Chia sẻ',
              tooltip: 'Chia sẻ bài viết',
              onTap: post.isHidden
                  ? null
                  : () {
                      final scope = PostShareScope.maybeOf(context);
                      if (scope == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Tính năng chia sẻ đang được phát triển')));
                        return;
                      }
                      showPostShareSheet(context, scope.create(post.id));
                    },
            ),
          ),
        ],
      );
}
