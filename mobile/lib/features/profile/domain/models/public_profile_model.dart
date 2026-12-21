class PublicProfileModel {
  final int id;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final DateTime? createdAt;
  final int totalPostCount;
  final int? friendsCount;

  const PublicProfileModel({
    required this.id,
    required this.displayName,
    this.bio,
    this.avatarId,
    this.createdAt,
    required this.totalPostCount,
    this.friendsCount,
  });

  PublicProfileModel copyWith({
    int? id,
    String? displayName,
    String? bio,
    String? avatarId,
    DateTime? createdAt,
    int? totalPostCount,
    int? friendsCount,
    bool clearFriendsCount = false,
  }) {
    return PublicProfileModel(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      bio: bio ?? this.bio,
      avatarId: avatarId ?? this.avatarId,
      createdAt: createdAt ?? this.createdAt,
      totalPostCount: totalPostCount ?? this.totalPostCount,
      friendsCount:
          clearFriendsCount ? null : friendsCount ?? this.friendsCount,
    );
  }
}
