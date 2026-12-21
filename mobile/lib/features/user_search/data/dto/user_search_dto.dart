class UserSearchDto {
  final int id;
  final String displayName;
  final String? bio;
  final String? avatarId;

  const UserSearchDto(this.id, this.displayName, this.bio, this.avatarId);

  factory UserSearchDto.fromJson(Map<String, dynamic> json) => UserSearchDto(
        json['id'] as int,
        json['displayName'] as String,
        json['bio'] as String?,
        json['avatarId'] as String?,
      );
}
