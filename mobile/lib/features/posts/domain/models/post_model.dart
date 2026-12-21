import '../../../reactions/domain/reaction.dart';

class PostModel {
  final int id;
  final int authorId;
  final String authorDisplayName;
  final String authorEmail;
  final String? authorAvatarId;
  final String text;
  final String? imageUrl;
  final List<String> imageUrls;
  List<String> get orderedImageUrls => imageUrls.isNotEmpty
      ? imageUrls
      : imageUrl == null || imageUrl!.isEmpty
          ? const []
          : [imageUrl!];
  final String? locationName;
  final DateTime? createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isSaved;
  final bool canSave;
  final ReactionSummary? reactionSummary;
  final String visibility;
  bool get isHidden => visibility == 'HIDDEN';

  const PostModel({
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

  PostModel copyWith({
    int? likeCount,
    int? commentCount,
    bool? isLiked,
    bool? isSaved,
    bool? canSave,
  }) {
    return PostModel(
      id: id,
      authorId: authorId,
      authorDisplayName: authorDisplayName,
      authorEmail: authorEmail,
      authorAvatarId: authorAvatarId,
      text: text,
      imageUrl: imageUrl,
      imageUrls: imageUrls,
      locationName: locationName,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      canSave: canSave ?? this.canSave,
      reactionSummary: reactionSummary,
      visibility: visibility,
    );
  }
}
