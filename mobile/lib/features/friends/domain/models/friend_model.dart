class FriendModel {
  final int userId;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final DateTime friendsSince;
  final int version;
  const FriendModel(
      {required this.userId,
      required this.displayName,
      this.bio,
      this.avatarId,
      required this.friendsSince,
      required this.version});
}

class FriendsPage {
  final List<FriendModel> items;
  final int totalElements;
  final int totalPages;
  final int currentPage;
  final int totalFriends;
  const FriendsPage(
      {required this.items,
      required this.totalElements,
      required this.totalPages,
      required this.currentPage,
      required this.totalFriends});
}
