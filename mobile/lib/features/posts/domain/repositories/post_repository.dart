import 'dart:io';
import '../models/paginated_result.dart';
import '../models/post_model.dart';

abstract class PostRepository {
  Future<List<PostModel>> getFeed({int page = 0, int size = 10});
  Future<PostModel> getPostById(int id);
  Future<PostModel> createPost({
    required String text,
    String? imageUrl,
    List<String>? imageUrls,
    String? locationName,
  });
  Future<PostModel> updatePost({
    required int id,
    required String text,
    String? imageUrl,
    List<String>? imageUrls,
    String? locationName,
    bool removeImage = false,
  });
  Future<void> deletePost(int id);
  Future<List<PostModel>> getMyPosts({int page = 0, int size = 10});
  Future<PaginatedResult<PostModel>> getMyPostsPaginated(
      {int page = 0, int size = 10});
  Future<void> likePost(int postId);
  Future<void> unlikePost(int postId);
  Future<String> uploadImage(File file);
  Future<void> discardUpload(String url);
}
