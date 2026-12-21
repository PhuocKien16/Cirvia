class BookmarkState {
  final int postId;
  final bool isSaved;
  final bool canSave;
  const BookmarkState(
      {required this.postId, required this.isSaved, required this.canSave});
}
