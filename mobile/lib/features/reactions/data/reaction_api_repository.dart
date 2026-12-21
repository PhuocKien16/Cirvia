import '../../../core/network/api_client.dart';
import '../domain/reaction.dart';
import '../domain/reaction_repository.dart';
import 'reaction_dto.dart';
import 'reactor_dto.dart';
import '../domain/reactor.dart';

class ReactionApiRepository implements ReactionRepository {
  final ApiClient api;
  ReactionApiRepository(this.api);
  String _path(ReactionTarget target) =>
      '/posts/${target.postId}${target.commentId == null ? '' : '/comments/${target.commentId}'}';
  @override
  Future<ReactionSummary> read(ReactionTarget target) async =>
      decodeReactionSummary(await api.get('${_path(target)}/reactions'));
  @override
  Future<ReactorPage> reactors(ReactionTarget target,
      {ReactionType? type, int page = 0, int size = 20}) async {
    if (page < 0 || size < 1 || size > 50) {
      throw ArgumentError('Invalid pagination');
    }
    final filter = type == null ? '' : '&type=${type.code}';
    return decodeReactorPage(
        await api.get(
            '${_path(target)}/reactions/users?page=$page&size=$size$filter'),
        page: page,
        size: size,
        type: type);
  }

  @override
  Future<ReactionSummary> set(
          ReactionTarget target, ReactionType? type) async =>
      decodeReactionSummary(type == null
          ? await api.delete('${_path(target)}/reaction')
          : await api
              .put('${_path(target)}/reaction', body: {'type': type.code}));
}
