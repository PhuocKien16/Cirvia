import '../../../reactions/domain/reaction.dart';
import 'dart:io';
import '../../../../core/network/api_client.dart';
import '../../../auth/data/dto/auth_dto.dart';
import '../../../auth/data/mappers/user_mapper.dart';
import '../../../auth/domain/models/user_model.dart';
import '../../../posts/data/dto/post_dto.dart';
import '../../../posts/data/mappers/post_mapper.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../../posts/domain/models/post_model.dart';
import '../../domain/models/public_profile_model.dart';
import '../../domain/repositories/profile_repository.dart';
import '../dto/public_profile_dto.dart';
import '../mappers/public_profile_mapper.dart';

class ProfileApiRepository implements ProfileRepository {
  final ApiClient _apiClient;

  final ReactionReadObserver? reactions;
  ProfileApiRepository(this._apiClient, {this.reactions});

  @override
  Future<UserModel> updateProfile({
    required String displayName,
    String? bio,
    String? avatarId,
  }) async {
    final response = await _apiClient.patch(
      '/users/me',
      body: {
        'displayName': displayName,
        'bio': bio,
        if (avatarId != null) 'avatarId': avatarId,
      },
    );

    final dto = UserDto.fromJson(response as Map<String, dynamic>);
    return UserMapper.toDomain(dto);
  }

  @override
  Future<String> uploadAvatar(File file) async {
    final response = await _apiClient.uploadMultipart('/media/upload', file);
    if (response != null && response['url'] != null) {
      return response['url'] as String;
    }
    throw ApiException('Không nhận được đường dẫn ảnh đại diện từ máy chủ');
  }

  @override
  Future<PublicProfileModel> getPublicProfile(int userId) async {
    final response = await _apiClient.get('/users/$userId');
    final dto = PublicProfileDto.fromJson(response as Map<String, dynamic>);
    return PublicProfileMapper.toDomain(dto);
  }

  @override
  Future<PaginatedResult<PostModel>> getUserPostsPaginated(
    int userId, {
    int page = 0,
    int size = 10,
  }) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.get(
      '/users/$userId/posts?page=$page&size=$size',
    );

    if (response is! Map<String, dynamic> ||
        response['content'] is! List ||
        response['totalElements'] is! int ||
        response['totalPages'] is! int ||
        response['number'] is! int) {
      throw ApiException(
          'Phản hồi danh sách bài viết không hợp lệ. Vui lòng thử lại.');
    }
    final content = response['content'] as List<dynamic>;
    final items = content.map((item) {
      final dto = PostDto.fromJson(item as Map<String, dynamic>);
      final model = PostMapper.toDomain(dto);
      if (stamp != null) {
        reactions?.acceptRead(
            ReactionTarget(model.id), model.reactionSummary, stamp);
      }
      return model;
    }).toList();

    return PaginatedResult(
      items: items,
      totalElements: response['totalElements'] as int,
      totalPages: response['totalPages'] as int,
      currentPage: response['number'] as int,
    );
  }
}
