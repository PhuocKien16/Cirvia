import '../../../../core/network/api_client.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../domain/models/friend_request_model.dart';
import '../../domain/repositories/friend_request_repository.dart';
import '../dto/friend_request_dto.dart';
import '../mappers/friend_request_mapper.dart';

class FriendRequestApiRepository implements FriendRequestRepository {
  final ApiClient _api;
  FriendRequestApiRepository(this._api);

  RelationshipModel _relationship(dynamic response) {
    try {
      return FriendRequestMapper.relationship(
          RelationshipDto.fromJson(response as Map<String, dynamic>));
    } on TypeError {
      throw ApiException('Phản hồi quan hệ không hợp lệ. Vui lòng thử lại.');
    }
  }

  @override
  Future<FriendRequestModel> getIncomingRequest(int requestId) async {
    final response = await _api.get('/friends/requests/$requestId');
    try {
      return FriendRequestMapper.request(
          FriendRequestDto.fromJson(response as Map<String, dynamic>));
    } on TypeError {
      throw ApiException('Thông tin lời mời không hợp lệ. Vui lòng thử lại.');
    } on FormatException {
      throw ApiException('Thời gian lời mời không hợp lệ. Vui lòng thử lại.');
    }
  }

  @override
  Future<RelationshipModel> getRelationship(int userId) async =>
      _relationship(await _api.get('/friends/relationship/$userId'));

  @override
  Future<RelationshipModel> sendRequest(int receiverId) async => _relationship(
      await _api.post('/friends/requests', body: {'receiverId': receiverId}));

  @override
  Future<RelationshipModel> respond(
      int requestId, int version, FriendRequestAction action) async {
    final path = '/friends/requests/$requestId';
    return _relationship(action == FriendRequestAction.cancel
        ? await _api.delete('$path?version=$version')
        : await _api.post('$path/${action.name}', body: {'version': version}));
  }

  @override
  Future<PaginatedResult<FriendRequestModel>> getRequests(
      {required bool incoming, int page = 0, int size = 20}) async {
    final direction = incoming ? 'incoming' : 'outgoing';
    final response =
        await _api.get('/friends/requests/$direction?page=$page&size=$size');
    if (response is! Map<String, dynamic> ||
        response['content'] is! List ||
        response['totalElements'] is! int ||
        response['totalPages'] is! int ||
        response['number'] is! int) {
      throw ApiException(
          'Phản hồi danh sách lời mời không hợp lệ. Vui lòng thử lại.');
    }
    try {
      return PaginatedResult(
          items: (response['content'] as List)
              .map((item) => FriendRequestMapper.request(
                  FriendRequestDto.fromJson(item as Map<String, dynamic>)))
              .toList(),
          totalElements: response['totalElements'] as int,
          totalPages: response['totalPages'] as int,
          currentPage: response['number'] as int);
    } on TypeError {
      throw ApiException('Thông tin lời mời không hợp lệ. Vui lòng thử lại.');
    } on FormatException {
      throw ApiException('Thời gian lời mời không hợp lệ. Vui lòng thử lại.');
    }
  }
}
