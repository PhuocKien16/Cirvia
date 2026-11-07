import 'dart:io';
import '../../../../core/network/api_client.dart';
import '../../domain/models/paginated_result.dart';
import '../../domain/models/post_model.dart';
import '../../domain/repositories/post_repository.dart';
import '../dto/post_dto.dart';
import '../mappers/post_mapper.dart';

class PostApiRepository implements PostRepository {
  final ApiClient _apiClient;

  PostApiRepository(this._apiClient);

  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) async {
    final response = await _apiClient.get('/posts?page=$page&size=$size');
    if (response == null || response['content'] == null) {
      return [];
    }
    final content = response['content'] as List<dynamic>;
    return content.map((item) {
      final dto = PostDto.fromJson(item as Map<String, dynamic>);
      return PostMapper.toDomain(dto);
    }).toList();
  }

  @override
  Future<PostModel> getPostById(int id) async {
    final response = await _apiClient.get('/posts/$id');
    final dto = PostDto.fromJson(response as Map<String, dynamic>);
    return PostMapper.toDomain(dto);
  }

  @override
  Future<PostModel> createPost({
    required String text,
    String? imageUrl,
    String? locationName,
  }) async {
    final response = await _apiClient.post(
      '/posts',
      body: {
        'text': text,
        'imageUrl': imageUrl,
        'locationName': locationName,
      },
    );
    final dto = PostDto.fromJson(response as Map<String, dynamic>);
    return PostMapper.toDomain(dto);
  }

  @override
  Future<PostModel> updatePost({
    required int id,
    required String text,
    String? imageUrl,
    String? locationName,
    bool removeImage = false,
  }) async {
    final response = await _apiClient.patch(
      '/posts/$id',
      body: {
        'text': text,
        'imageUrl': imageUrl,
        'locationName': locationName,
        'removeImage': removeImage,
      },
    );
    final dto = PostDto.fromJson(response as Map<String, dynamic>);
    return PostMapper.toDomain(dto);
  }

  @override
  Future<void> deletePost(int id) async {
    await _apiClient.delete('/posts/$id');
  }

  @override
  Future<List<PostModel>> getMyPosts({int page = 0, int size = 10}) async {
    final result = await getMyPostsPaginated(page: page, size: size);
    return result.items;
  }

  @override
  Future<PaginatedResult<PostModel>> getMyPostsPaginated({int page = 0, int size = 10}) async {
    final response = await _apiClient.get('/posts/me?page=$page&size=$size');
    if (response == null || response['content'] == null) {
      return const PaginatedResult(
        items: [],
        totalElements: 0,
        totalPages: 0,
        currentPage: 0,
      );
    }
    final content = response['content'] as List<dynamic>;
    final items = content.map((item) {
      final dto = PostDto.fromJson(item as Map<String, dynamic>);
      return PostMapper.toDomain(dto);
    }).toList();

    return PaginatedResult(
      items: items,
      totalElements: response['totalElements'] as int? ?? items.length,
      totalPages: response['totalPages'] as int? ?? 1,
      currentPage: response['number'] as int? ?? page,
    );
  }

  @override
  Future<void> likePost(int postId) async {
    await _apiClient.post('/posts/$postId/like');
  }

  @override
  Future<void> unlikePost(int postId) async {
    await _apiClient.delete('/posts/$postId/like');
  }

  @override
  Future<String> uploadImage(File file) async {
    final response = await _apiClient.uploadMultipart('/media/upload', file);
    if (response != null && response['url'] != null) {
      return response['url'] as String;
    }
    throw Exception('Không nhận được đường dẫn ảnh từ máy chủ');
  }
}
