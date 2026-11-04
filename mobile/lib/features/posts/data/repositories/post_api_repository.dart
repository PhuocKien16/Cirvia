import 'dart:io';
import '../../../../core/network/api_client.dart';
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
  Future<List<PostModel>> getMyPosts({int page = 0, int size = 10}) async {
    final response = await _apiClient.get('/posts/me?page=$page&size=$size');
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

