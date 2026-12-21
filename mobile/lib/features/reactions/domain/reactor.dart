import 'reaction.dart';

class Reactor {
  final int userId;
  final String displayName;
  final String? avatarUrl;
  final ReactionType reactionType;
  const Reactor(
      this.userId, this.displayName, this.avatarUrl, this.reactionType);
}

class VisibleReactionSummary {
  final int totalCount;
  final Map<ReactionType, int> counts;
  VisibleReactionSummary(this.totalCount, Map<ReactionType, int> counts)
      : counts = Map.unmodifiable(counts);
}

class ReactorPage {
  final List<Reactor> items;
  final int totalElements, totalPages, currentPage;
  final VisibleReactionSummary visibleSummary;
  ReactorPage(List<Reactor> items, this.totalElements, this.totalPages,
      this.currentPage, this.visibleSummary)
      : items = List.unmodifiable(items);
}
