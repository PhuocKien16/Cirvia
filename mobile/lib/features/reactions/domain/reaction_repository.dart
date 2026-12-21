import 'reaction.dart';
import 'reactor.dart';

abstract class ReactionRepository {
  Future<ReactionSummary> read(ReactionTarget target);
  Future<ReactionSummary> set(ReactionTarget target, ReactionType? type);
  Future<ReactorPage> reactors(ReactionTarget target,
      {ReactionType? type, int page = 0, int size = 20});
}
