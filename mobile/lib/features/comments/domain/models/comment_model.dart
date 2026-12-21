import '../../../reactions/domain/reaction.dart';

class CommentModel {
  final int id;
  final int postId;
  final int authorId;
  final String authorDisplayName;
  final String? authorAvatarId;
  final String text;
  final int? parentCommentId;
  final DateTime? createdAt;
  final bool isAuthor;
  final ReactionSummary? reactionSummary;

  const CommentModel({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorDisplayName,
    this.authorAvatarId,
    required this.text,
    this.parentCommentId,
    this.createdAt,
    required this.isAuthor,
    this.reactionSummary,
  });
}
