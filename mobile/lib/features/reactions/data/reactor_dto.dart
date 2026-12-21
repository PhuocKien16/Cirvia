import '../domain/reaction.dart';
import '../domain/reactor.dart';

ReactorPage decodeReactorPage(dynamic value,
    {required int page, required int size, ReactionType? type}) {
  final json = Map<String, dynamic>.from(value as Map);
  final summary = Map<String, dynamic>.from(json['visibleSummary'] as Map);
  final raw = Map<String, dynamic>.from(summary['counts'] as Map);
  final counts = <ReactionType, int>{};
  for (final reaction in ReactionType.values) {
    final count = raw[reaction.code];
    if (count is! int || count < 0) {
      throw const FormatException('Invalid visible count');
    }
    counts[reaction] = count;
  }
  final total = summary['totalCount'];
  final elements = json['totalElements'], pages = json['totalPages'];
  if (total is! int ||
      total < 0 ||
      total != counts.values.fold<int>(0, (a, b) => a + b) ||
      elements is! int ||
      elements < 0 ||
      elements != (type == null ? total : counts[type]) ||
      pages is! int ||
      pages != (elements + size - 1) ~/ size ||
      json['currentPage'] != page) {
    throw const FormatException('Invalid reactor page totals');
  }
  final items = <Reactor>[];
  var previousId = 0;
  for (final value in json['items'] as List) {
    final row = Map<String, dynamic>.from(value as Map);
    final id = row['userId'],
        name = row['displayName'],
        avatar = row['avatarUrl'];
    final reaction = ReactionType.values
        .where((v) => v.code == row['reactionType'])
        .firstOrNull;
    if (id is! int ||
        id <= previousId ||
        name is! String ||
        name.trim().isEmpty ||
        (avatar != null && avatar is! String) ||
        reaction == null ||
        (type != null && type != reaction) ||
        counts[reaction] == 0) {
      throw const FormatException('Invalid public reactor');
    }
    previousId = id;
    items.add(Reactor(id, name, avatar as String?, reaction));
  }
  final expected = (elements - page * size).clamp(0, size);
  if (items.length != expected) {
    throw const FormatException('Invalid reactor page length');
  }
  return ReactorPage(
      items, elements, pages, page, VisibleReactionSummary(total, counts));
}
