class FriendDto {
  final int userId;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final DateTime friendsSince;
  final int version;
  const FriendDto(this.userId, this.displayName, this.bio, this.avatarId,
      this.friendsSince, this.version);
  factory FriendDto.fromJson(Map<String, dynamic> json) => FriendDto(
      json['userId'] as int,
      json['displayName'] as String,
      json['bio'] as String?,
      json['avatarId'] as String?,
      DateTime.parse(json['friendsSince'] as String),
      json['version'] as int);
}
