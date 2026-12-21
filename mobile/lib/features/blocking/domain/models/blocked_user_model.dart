class BlockedUserModel {
  final int userId;
  final String displayName;
  final String? avatarId;
  final DateTime blockedAt;
  const BlockedUserModel(
      {required this.userId,
      required this.displayName,
      this.avatarId,
      required this.blockedAt});
}
