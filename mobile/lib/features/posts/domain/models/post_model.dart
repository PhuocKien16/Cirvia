class PostModel {
  final int id;
  final int authorId;
  final String authorDisplayName;
  final String authorEmail;
  final String? authorAvatarId;
  final String text;
  final String? imageUrl;
  final String? locationName;
  final DateTime? createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;

  const PostModel({
    required this.id,
    required this.authorId,
    required this.authorDisplayName,
    required this.authorEmail,
    this.authorAvatarId,
    required this.text,
    this.imageUrl,
    this.locationName,
    this.createdAt,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
  });

  PostModel copyWith({
    int? likeCount,
    int? commentCount,
    bool? isLiked,
  }) {
    return PostModel(
      id: id,
      authorId: authorId,
      authorDisplayName: authorDisplayName,
      authorEmail: authorEmail,
      authorAvatarId: authorAvatarId,
      text: text,
      imageUrl: imageUrl,
      locationName: locationName,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
    );
  }
}

