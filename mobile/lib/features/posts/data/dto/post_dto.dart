class PostDto {
  final int id;
  final int authorId;
  final String authorDisplayName;
  final String authorEmail;
  final String? authorAvatarId;
  final String text;
  final String? imageUrl;
  final String? locationName;
  final String? createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;

  PostDto({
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

  factory PostDto.fromJson(Map<String, dynamic> json) {
    return PostDto(
      id: json['id'] as int,
      authorId: json['authorId'] as int,
      authorDisplayName: json['authorDisplayName'] as String? ?? 'Thành viên Cirvia',
      authorEmail: json['authorEmail'] as String? ?? '',
      authorAvatarId: json['authorAvatarId'] as String?,
      text: json['text'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
      locationName: json['locationName'] as String?,
      createdAt: json['createdAt'] as String?,
      likeCount: json['likeCount'] as int? ?? 0,
      commentCount: json['commentCount'] as int? ?? 0,
      isLiked: json['isLiked'] as bool? ?? (json['liked'] as bool? ?? false),
    );
  }
}

