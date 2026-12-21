import 'dart:io';
import '../../../auth/domain/models/user_model.dart';
import '../../../posts/domain/models/paginated_result.dart';
import '../../../posts/domain/models/post_model.dart';
import '../models/public_profile_model.dart';

abstract class ProfileRepository {
  Future<UserModel> updateProfile({
    required String displayName,
    String? bio,
    String? avatarId,
  });

  Future<String> uploadAvatar(File file);

  Future<PublicProfileModel> getPublicProfile(int userId);

  Future<PaginatedResult<PostModel>> getUserPostsPaginated(
    int userId, {
    int page = 0,
    int size = 10,
  });
}
