import '../../../reactions/domain/reaction.dart';
import '../../../reactions/data/reaction_dto.dart';

class PostDto {
  final int id;
  final int authorId;
  final String authorDisplayName;
  final String authorEmail;
  final String? authorAvatarId;
  final String text;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? locationName;
  final String? createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isSaved;
  final bool canSave;
  final ReactionSummary? reactionSummary;
  final String visibility;

  PostDto({
    required this.id,
    required this.authorId,
    required this.authorDisplayName,
    required this.authorEmail,
    this.authorAvatarId,
    required this.text,
    this.imageUrl,
    this.imageUrls = const [],
    this.locationName,
    this.createdAt,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
    this.isSaved = false,
    this.canSave = false,
    this.reactionSummary,
    this.visibility = 'PUBLISHED',
  });

  factory PostDto.fromJson(Map<String, dynamic> json) {
    final media = (json['media'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((row) =>
            row['type'] == 'IMAGE' &&
            row['url'] is String &&
            (row['url'] as String).isNotEmpty)
        .toList()
      ..sort(
          (a, b) => (a['sortOrder'] as int).compareTo(b['sortOrder'] as int));
    return PostDto(
      id: json['id'] as int,
      visibility: json['visibility'] as String? ?? 'PUBLISHED',
      authorId: json['authorId'] as int,
      authorDisplayName:
          json['authorDisplayName'] as String? ?? 'Thành viên Cirvia',
      authorEmail: json['authorEmail'] as String? ?? '',
      authorAvatarId: json['authorAvatarId'] as String?,
      text: json['text'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
      imageUrls: List.unmodifiable(media.map((row) => row['url'] as String)),
      locationName: json['locationName'] as String?,
      createdAt: json['createdAt'] as String?,
      likeCount: json['likeCount'] as int? ?? 0,
      commentCount: json['commentCount'] as int? ?? 0,
      isLiked: json['isLiked'] as bool? ?? (json['liked'] as bool? ?? false),
      isSaved: json['isSaved'] as bool? ?? false,
      canSave: json['canSave'] as bool? ?? false,
      reactionSummary: json['reactionSummary'] == null
          ? null
          : decodeReactionSummary(json['reactionSummary']),
    );
  }
}
