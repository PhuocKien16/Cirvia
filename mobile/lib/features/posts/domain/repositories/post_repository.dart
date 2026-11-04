import 'dart:io';
import '../models/post_model.dart';

abstract class PostRepository {
  Future<List<PostModel>> getFeed({int page = 0, int size = 10});
  Future<PostModel> getPostById(int id);
  Future<PostModel> createPost({
    required String text,
    String? imageUrl,
    String? locationName,
  });
  Future<List<PostModel>> getMyPosts({int page = 0, int size = 10});
  Future<void> likePost(int postId);
  Future<void> unlikePost(int postId);
  Future<String> uploadImage(File file);
}

