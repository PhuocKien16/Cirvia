import '../../../reactions/domain/reaction.dart';
import '../../../reactions/data/reaction_dto.dart';

class CommentDto {
  final int id;
  final int postId;
  final int authorId;
  final String authorDisplayName;
  final String? authorAvatarId;
  final String text;
  final int? parentCommentId;
  final String? createdAt;
  final bool isAuthor;
  final ReactionSummary? reactionSummary;

  CommentDto({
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

  factory CommentDto.fromJson(Map<String, dynamic> json) {
    return CommentDto(
      id: json['id'] as int,
      postId: json['postId'] as int,
      authorId: json['authorId'] as int,
      authorDisplayName: json['authorDisplayName'] as String? ?? 'Thành viên',
      authorAvatarId: json['authorAvatarId'] as String?,
      text: json['text'] as String? ?? '',
      parentCommentId: json['parentCommentId'] as int?,
      createdAt: json['createdAt'] as String?,
      isAuthor: json['author'] as bool? ?? (json['isAuthor'] as bool? ?? false),
      reactionSummary: json['reactionSummary'] == null
          ? null
          : decodeReactionSummary(json['reactionSummary']),
    );
  }
}
