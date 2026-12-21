class PublicProfileDto {
  final int id;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final String? createdAt;
  final int totalPostCount;
  final int? friendsCount;

  const PublicProfileDto({
    required this.id,
    required this.displayName,
    this.bio,
    this.avatarId,
    this.createdAt,
    required this.totalPostCount,
    this.friendsCount,
  });

  factory PublicProfileDto.fromJson(Map<String, dynamic> json) {
    return PublicProfileDto(
      id: json['id'] as int,
      displayName: json['displayName'] as String? ?? '',
      bio: json['bio'] as String?,
      avatarId: json['avatarId'] as String?,
      createdAt: json['createdAt'] as String?,
      totalPostCount: json['totalPostCount'] as int,
      friendsCount: json['friendsCount'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'displayName': displayName,
      'bio': bio,
      'avatarId': avatarId,
      'createdAt': createdAt,
      'totalPostCount': totalPostCount,
      if (friendsCount != null) 'friendsCount': friendsCount,
    };
  }
}
