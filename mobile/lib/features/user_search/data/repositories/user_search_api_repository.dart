import '../../../../core/network/api_client.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../domain/models/user_search_model.dart';
import '../../domain/repositories/user_search_repository.dart';
import '../dto/user_search_dto.dart';
import '../mappers/user_search_mapper.dart';

class UserSearchApiRepository implements UserSearchRepository {
  final ApiClient _apiClient;
  UserSearchApiRepository(this._apiClient);

  @override
  Future<PaginatedResult<UserSearchModel>> searchUsers(String query,
      {int page = 0, int size = 20}) async {
    final endpoint = Uri(path: '/users/search', queryParameters: {
      'q': query,
      'page': '$page',
      'size': '$size',
    }).toString();
    final response = await _apiClient.get(endpoint);
    if (response is! Map<String, dynamic> ||
        response['content'] is! List ||
        response['totalElements'] is! int ||
        response['totalPages'] is! int ||
        response['number'] is! int) {
      throw ApiException('Phản hồi tìm kiếm không hợp lệ. Vui lòng thử lại.');
    }
    try {
      return PaginatedResult(
        items: (response['content'] as List)
            .map((item) => UserSearchMapper.toDomain(
                UserSearchDto.fromJson(item as Map<String, dynamic>)))
            .toList(),
        totalElements: response['totalElements'] as int,
        totalPages: response['totalPages'] as int,
        currentPage: response['number'] as int,
      );
    } on TypeError {
      throw ApiException('Phản hồi tìm kiếm không hợp lệ. Vui lòng thử lại.');
    }
  }
}
