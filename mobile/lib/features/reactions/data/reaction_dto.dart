import '../domain/reaction.dart';

ReactionSummary decodeReactionSummary(dynamic value) {
  final json = Map<String, dynamic>.from(value as Map);
  final raw = Map<String, dynamic>.from(json['counts'] as Map);
  final counts = <ReactionType, int>{};
  for (final type in ReactionType.values) {
    final count = raw[type.code];
    if (count is! int || count < 0) {
      throw const FormatException('Invalid reaction count');
    }
    counts[type] = count;
  }
  final total = json['totalCount'];
  if (total is! int || total != counts.values.fold<int>(0, (a, b) => a + b)) {
    throw const FormatException('Invalid reaction total');
  }
  final code = json['myReaction'];
  final mine = code == null
      ? null
      : ReactionType.values.firstWhere((v) => v.code == code);
  if (json['likeCount'] != counts[ReactionType.like] ||
      json['isLiked'] != (mine == ReactionType.like) ||
      (mine != null && counts[mine] == 0)) {
    throw const FormatException('Invalid legacy reaction fields');
  }
  return ReactionSummary(total, Map.unmodifiable(counts), mine);
}
