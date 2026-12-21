import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/repositories/post_repository.dart';
import 'package:cirvia_mobile/features/posts/presentation/controllers/post_controller.dart';

class FakePostRepository implements PostRepository {
  List<PostModel> posts = [];
  bool shouldThrowOnLike = false;

  @override
  Future<List<PostModel>> getFeed({int page = 0, int size = 10}) async {
    return List.from(posts);
  }

  @override
  Future<PostModel> getPostById(int id) async {
    return posts.firstWhere((p) => p.id == id);
  }

  @override
  Future<PostModel> createPost({
    required String text,
    String? imageUrl,
    List<String>? imageUrls,
    String? locationName,
  }) async {
    final newPost = PostModel(
      id: posts.length + 1,
      authorId: 1,
      authorDisplayName: 'Test Author',
      authorEmail: 'author@cirvia.vn',
      text: text,
      imageUrl: imageUrls == null ? imageUrl : imageUrls.firstOrNull,
      imageUrls: imageUrls ?? const [],
      locationName: locationName,
      createdAt: DateTime.now(),
      likeCount: 0,
      commentCount: 0,
      isLiked: false,
    );
    posts.insert(0, newPost);
    return newPost;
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
    final index = posts.indexWhere((p) => p.id == id);
    final originalImages = posts[index].orderedImageUrls;
    final images = imageUrls ??
        (removeImage
            ? originalImages.skip(1).toList()
            : imageUrl != null
                ? [imageUrl, ...originalImages.skip(1)]
                : originalImages);
    final updated = PostModel(
      id: id,
      authorId: posts[index].authorId,
      authorDisplayName: posts[index].authorDisplayName,
      authorEmail: posts[index].authorEmail,
      text: text,
      imageUrl: images.firstOrNull,
      imageUrls: images,
      locationName: locationName,
      createdAt: posts[index].createdAt,
      likeCount: posts[index].likeCount,
      commentCount: posts[index].commentCount,
      isLiked: posts[index].isLiked,
    );
    posts[index] = updated;
    return updated;
  }

  @override
  Future<void> deletePost(int id) async {
    posts.removeWhere((p) => p.id == id);
  }

  @override
  Future<List<PostModel>> getMyPosts({int page = 0, int size = 10}) async {
    return List.from(posts);
  }

  @override
  Future<PaginatedResult<PostModel>> getMyPostsPaginated(
      {int page = 0, int size = 10}) async {
    return PaginatedResult(
      items: posts,
      totalElements: posts.length,
      totalPages: 1,
      currentPage: 0,
    );
  }

  @override
  Future<void> likePost(int postId) async {
    if (shouldThrowOnLike) throw Exception('Network error on like');
  }

  @override
  Future<void> unlikePost(int postId) async {
    if (shouldThrowOnLike) throw Exception('Network error on unlike');
  }

  @override
  Future<String> uploadImage(File file) async {
    return '/uploads/test_upload.jpg';
  }

  @override
  Future<void> discardUpload(String url) async {}
}

void main() {
  group('PostController Tests', () {
    late FakePostRepository fakeRepository;
    late PostController controller;

    setUp(() {
      fakeRepository = FakePostRepository();
      controller = PostController(fakeRepository);
    });

    test('loadFeed populates posts list correctly', () async {
      fakeRepository.posts = [
        PostModel(
          id: 101,
          authorId: 1,
          authorDisplayName: 'User A',
          authorEmail: 'a@cirvia.vn',
          text: 'Feed Post 1',
          likeCount: 5,
          commentCount: 2,
          isLiked: false,
        ),
      ];

      await controller.loadFeed(refresh: true);
      expect(controller.posts.length, 1);
      expect(controller.posts.first.text, 'Feed Post 1');
      expect(controller.isLoading, false);
      expect(controller.errorMessage, isNull);
    });

    test('createPost adds post to the top of feed', () async {
      final created = await controller.createPost(
        text: 'New Post Content',
        locationName: 'Đà Nẵng',
      );

      expect(created, isNotNull);
      expect(controller.posts.first.text, 'New Post Content');
      expect(controller.posts.first.locationName, 'Đà Nẵng');
    });

    test('updatePost updates post content in feed', () async {
      final initial = await controller.createPost(text: 'Initial Text');
      expect(initial, isNotNull);

      final updated = await controller.updatePost(
        id: initial!.id,
        text: 'Updated Text Content',
        locationName: 'Hội An',
      );

      expect(updated, isNotNull);
      expect(updated!.text, 'Updated Text Content');
      expect(controller.posts.first.text, 'Updated Text Content');
    });

    test('deletePost removes post from feed', () async {
      final post = await controller.createPost(text: 'To be deleted');
      expect(controller.posts.isNotEmpty, true);

      final success = await controller.deletePost(post!.id);
      expect(success, true);
      expect(controller.posts.any((p) => p.id == post.id), false);
    });

    test('toggleLike performs optimistic update and rolls back on failure',
        () async {
      final post = await controller.createPost(text: 'Like Test Post');
      expect(post, isNotNull);

      // Normal like succeeds
      final liked = await controller.toggleLike(post!);
      expect(liked, true);
      expect(controller.posts.first.isLiked, true);
      expect(controller.posts.first.likeCount, 1);

      // Failing unlike triggers rollback
      fakeRepository.shouldThrowOnLike = true;
      final failed = await controller.toggleLike(controller.posts.first);
      expect(failed, false);
      // Rolled back to previous state
      expect(controller.posts.first.isLiked, true);
      expect(controller.posts.first.likeCount, 1);
    });
  });
}
