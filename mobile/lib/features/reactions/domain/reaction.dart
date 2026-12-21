enum ReactionType {
  like('LIKE', 'Thích', '👍'),
  love('LOVE', 'Yêu thích', '❤️'),
  care('CARE', 'Thương thương', '🥰'),
  haha('HAHA', 'Haha', '😆'),
  wow('WOW', 'Wow', '😮'),
  sad('SAD', 'Buồn', '😢'),
  angry('ANGRY', 'Phẫn nộ', '😡');

  final String code, label, emoji;
  const ReactionType(this.code, this.label, this.emoji);
}

class ReactionTarget {
  final int postId;
  final int? commentId;
  const ReactionTarget(this.postId, [this.commentId]);
  @override
  bool operator ==(Object other) =>
      other is ReactionTarget &&
      postId == other.postId &&
      commentId == other.commentId;
  @override
  int get hashCode => Object.hash(postId, commentId);
}

class ReactionSummary {
  final int totalCount;
  final Map<ReactionType, int> counts;
  final ReactionType? myReaction;
  const ReactionSummary(this.totalCount, this.counts, this.myReaction);
  int get likeCount => counts[ReactionType.like] ?? 0;
  bool get isLiked => myReaction == ReactionType.like;
}

class ReactionReadStamp {
  final int session, order;
  final Map<ReactionTarget, int> versions;
  const ReactionReadStamp(this.session, this.order, this.versions);
}

/// Data repositories publish only real, session-scoped server summaries.
abstract class ReactionReadObserver {
  ReactionReadStamp beginRead();
  void acceptRead(
      ReactionTarget target, ReactionSummary? summary, ReactionReadStamp stamp);
}
