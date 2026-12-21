import '../../../reactions/domain/reaction.dart';
import 'dart:io';
import '../../../../core/network/api_client.dart';
import '../../domain/models/paginated_result.dart';
import '../../domain/models/post_model.dart';
import '../../domain/repositories/post_repository.dart';
import '../dto/post_dto.dart';
import '../mappers/post_mapper.dart';

class PostApiRepository implements PostRepository {
  final ApiClient _apiClient;

  final ReactionReadObserver? reactions;
  PostApiRepository(this._apiClient, {this.reactions});
  PostModel _post(dynamic value, ReactionReadStamp? stamp) {
    final model =
        PostMapper.toDomain(PostDto.fromJson(value as Map<String, dynamic>));
    if (stamp != null) {
      reactions?.acceptRead(
          ReactionTarget(model.id), model.reactionSummary, stamp);
    }
    return model;
  }

  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.get('/posts?page=$page&size=$size');
    if (response == null || response['content'] == null) {
      return [];
    }
    final content = response['content'] as List<dynamic>;
    return content.map((item) {
      return _post(item, stamp);
    }).toList();
  }

  @override
  Future<PostModel> getPostById(int id) async {
    final stamp = reactions?.beginRead();
    try {
      final response = await _apiClient.get('/posts/$id');
      return _post(response, stamp);
    } catch (error) {
      if (error is ApiException &&
          [401, 403, 404].contains(error.statusCode) &&
          stamp != null) {
        reactions?.acceptRead(ReactionTarget(id), null, stamp);
      }
      rethrow;
    }
  }

  @override
  Future<PostModel> createPost({
    required String text,
    String? imageUrl,
    List<String>? imageUrls,
    String? locationName,
  }) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.post(
      '/posts',
      body: {
        'text': text,
        if (imageUrls != null) 'imageUrls': imageUrls else 'imageUrl': imageUrl,
        'locationName': locationName,
      },
    );
    return _post(response, stamp);
  }

  @override
  Future<PostModel> updatePost({
    required int id,
    required String text,
    String? imageUrl,
    List<String>? imageUrls,
    String? locationName,
    bool removeImage = false,
  }) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.patch(
      '/posts/$id',
      body: {
        'text': text,
        if (imageUrls != null) 'imageUrls': imageUrls else 'imageUrl': imageUrl,
        'locationName': locationName,
        if (imageUrls == null) 'removeImage': removeImage,
      },
    );
    return _post(response, stamp);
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
  Future<PaginatedResult<PostModel>> getMyPostsPaginated(
      {int page = 0, int size = 10}) async {
    final stamp = reactions?.beginRead();
    final response = await _apiClient.get('/posts/me?page=$page&size=$size');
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
      return _post(item, stamp);
    }).toList();

    return PaginatedResult(
      items: items,
      totalElements: response['totalElements'] as int,
      totalPages: response['totalPages'] as int,
      currentPage: response['number'] as int,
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

  Future<String> _encodedFileName(File file) async {
    // Android's picker can resize an opaque PNG into JPEG without renaming it.
    // Match the multipart filename to the encoded bytes; the server still fully decodes it.
    final input = await file.open();
    final List<int> header;
    try {
      header = await input.read(16);
    } finally {
      await input.close();
    }
    final String extension;
    if (header.length >= 3 &&
        header[0] == 0xff &&
        header[1] == 0xd8 &&
        header[2] == 0xff) {
      extension = 'jpg';
    } else if (header.length >= 8 &&
        header.take(8).join(',') == '137,80,78,71,13,10,26,10') {
      extension = 'png';
    } else if (header.length >= 12 &&
        String.fromCharCodes(header.take(4)) == 'RIFF' &&
        String.fromCharCodes(header.skip(8).take(4)) == 'WEBP') {
      extension = 'webp';
    } else {
      throw ApiException('Chỉ hỗ trợ ảnh JPEG, PNG hoặc WebP hợp lệ.');
    }
    return 'photo.$extension';
  }

  @override
  Future<String> uploadImage(File file) async {
    // Capture ApiClient's session before awaiting header IO, so A's file cannot upload as B.
    final response = await _apiClient.uploadMultipart('/media/upload', file,
        fileName: _encodedFileName(file));
    if (response != null && response['url'] != null) {
      return response['url'] as String;
    }
    throw Exception('Không nhận được đường dẫn ảnh từ máy chủ');
  }

  @override
  Future<void> discardUpload(String url) async {
    final key = Uri.parse(url).pathSegments.last;
    await _apiClient.delete('/media/uploads/${Uri.encodeComponent(key)}');
  }
}
