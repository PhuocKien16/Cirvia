class UserSearchModel {
  final int id;
  final String displayName;
  final String? bio;
  final String? avatarId;

  const UserSearchModel({
    required this.id,
    required this.displayName,
    this.bio,
    this.avatarId,
  });
}
