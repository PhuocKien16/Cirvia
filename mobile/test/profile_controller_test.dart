import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/domain/models/user_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/features/profile/domain/models/public_profile_model.dart';
import 'package:cirvia_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:cirvia_mobile/features/profile/presentation/controllers/profile_controller.dart';
import 'post_controller_test.dart' show FakePostRepository;

PostModel post(int id) => PostModel(
    id: id,
    authorId: 1,
    authorDisplayName: 'A',
    authorEmail: '',
    text: 'Bài $id',
    likeCount: 4,
    commentCount: 2,
    isLiked: false);
PaginatedResult<PostModel> page(int n, List<int> ids, {int total = 23}) =>
    PaginatedResult(
        items: ids.map(post).toList(),
        totalElements: total,
        totalPages: (total / 10).ceil(),
        currentPage: n);

class PagedPosts extends FakePostRepository {
  late Future<PaginatedResult<PostModel>> Function(int) fetch;
  @override
  Future<PaginatedResult<PostModel>> getMyPostsPaginated(
          {int page = 0, int size = 10}) =>
      fetch(page);
}

const user = UserModel(
    id: 1,
    email: 'a@cirvia.vn',
    displayName: 'A mới',
    role: UserRole.user,
    status: UserStatus.active);

class Profiles implements ProfileRepository {
  int saves = 0;
  int uploads = 0;
  bool failUpload = false;
  Completer<UserModel>? saveGate;
  @override
  Future<UserModel> updateProfile(
      {required String displayName, String? bio, String? avatarId}) async {
    saves++;
    return saveGate == null ? user : await saveGate!.future;
  }

  @override
  Future<String> uploadAvatar(File file) async {
    uploads++;
    if (failUpload) throw Exception('Lỗi upload');
    return '/uploads/1-avatar.png';
  }

  @override
  Future<PublicProfileModel> getPublicProfile(int userId) async =>
      PublicProfileModel(id: userId, displayName: 'A', totalPostCount: 23);
  @override
  Future<PaginatedResult<PostModel>> getUserPostsPaginated(int userId,
          {int page = 0, int size = 10}) async =>
      throw UnimplementedError();
}

void main() {
  test(
      'uses total metadata, deduplicates overlapping pages and stops at the last page',
      () async {
    final posts = PagedPosts()
      ..fetch = (n) async => switch (n) {
            0 => page(0, List.generate(10, (i) => i + 1)),
            1 => page(1, List.generate(10, (i) => i + 10)),
            _ => page(2, [20, 21, 22, 23]),
          };
    final controller = ProfileController(posts);
    await controller.loadProfilePosts();
    expect(controller.totalPostCount, 23);
    expect(controller.loadedPostCount, 10);
    await controller.loadMorePosts();
    await controller.loadMorePosts();
    expect(controller.myPosts.map((p) => p.id).toSet().length, 23);
    expect(controller.myPosts.first.likeCount, 4);
    expect(controller.hasMore, false);
    controller.dispose();
  });

  test('ignores a response from the previous account after clear', () async {
    final delayed = Completer<PaginatedResult<PostModel>>();
    final posts = PagedPosts()..fetch = (_) => delayed.future;
    final controller = ProfileController(posts);
    final pending = controller.loadProfilePosts();
    controller.clear();
    posts.fetch = (_) async => page(0, [100], total: 1);
    await controller.loadProfilePosts();
    delayed.complete(page(0, [1], total: 1));
    await pending;
    expect(controller.myPosts.single.id, 100);
    controller.dispose();
  });

  test('refresh invalidates an older load-more request', () async {
    final delayed = Completer<PaginatedResult<PostModel>>();
    final posts = PagedPosts()
      ..fetch = (n) => n == 0 ? Future.value(page(0, [1])) : delayed.future;
    final controller = ProfileController(posts);
    await controller.loadProfilePosts();
    final more = controller.loadMorePosts();
    posts.fetch = (_) async => page(0, [50], total: 1);
    await controller.loadProfilePosts(refresh: true);
    delayed.complete(page(1, [2]));
    await more;
    expect(controller.myPosts.single.id, 50);
    controller.dispose();
  });

  test(
      'load-more errors remain visible and can be retried without advancing the page',
      () async {
    final posts = PagedPosts()
      ..fetch = (n) async {
        if (n == 1) throw Exception('Offline');
        return page(0, [1]);
      };
    final controller = ProfileController(posts);
    await controller.loadProfilePosts();
    await controller.loadMorePosts();
    expect(controller.errorMessage, contains('Offline'));
    expect(controller.currentPage, 0);
    expect(controller.hasMore, true);
    posts.fetch = (_) async => page(1, [2]);
    await controller.loadMorePosts();
    expect(controller.currentPage, 1);
    expect(controller.errorMessage, isNull);
    controller.dispose();
  });

  test('blocks duplicate saves and discards updates completed after logout',
      () async {
    final profiles = Profiles()..saveGate = Completer<UserModel>();
    final controller = ProfileController(PagedPosts(), profiles);
    final pending = controller.updateProfile(displayName: 'Tên mới');
    expect(await controller.updateProfile(displayName: 'Trùng'), isNull);
    expect(profiles.saves, 1);
    controller.clear();
    profiles.saveGate!.complete(user);
    expect(await pending, isNull);
    controller.dispose();
  });

  test(
      'failed upload never invokes the profile update and keeps an actionable error',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('cirvia_profile_test');
    final file = File('${directory.path}/avatar.png');
    await file.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    final profiles = Profiles()..failUpload = true;
    final controller = ProfileController(PagedPosts(), profiles);
    try {
      expect(
          await controller.updateProfile(
              displayName: 'Tên', newAvatarFile: file),
          isNull);
      expect(profiles.uploads, 1);
      expect(profiles.saves, 0);
      expect(controller.profileUpdateError, contains('Lỗi upload'));
      expect(controller.isSavingProfile, false);
    } finally {
      controller.dispose();
      await file.delete();
      await directory.delete();
    }
  });

  test(
      'rejects invalid names, biographies and disguised avatar files before saving',
      () async {
    final profiles = Profiles();
    final controller = ProfileController(PagedPosts(), profiles);
    expect(await controller.updateProfile(displayName: '   '), isNull);
    expect(await controller.updateProfile(displayName: 'A' * 51), isNull);
    expect(await controller.updateProfile(displayName: 'A', bio: 'B' * 301),
        isNull);
    final directory =
        await Directory.systemTemp.createTemp('cirvia_invalid_avatar');
    final file = File('${directory.path}/avatar.jpg');
    try {
      await file.writeAsString('not a JPEG');
      expect(
          await controller.updateProfile(displayName: 'A', newAvatarFile: file),
          isNull);
      expect(profiles.saves, 0);
      expect(profiles.uploads, 0);
    } finally {
      controller.dispose();
      await file.delete();
      await directory.delete();
    }
  });
}
