import '../../../../core/network/api_exception.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthMockRepository implements AuthRepository {
  UserModel _currentUser = UserModel(
    id: 1,
    email: 'user@cirvia.vn',
    displayName: 'Nguyễn Văn A',
    bio: 'Thành viên cộng đồng Cirvia',
    avatarId: null,
    role: UserRole.user,
    status: UserStatus.active,
    createdAt: DateTime.now(),
  );

  @override
  Future<UserModel> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _currentUser = UserModel(
      id: 2,
      email: email.trim().toLowerCase(),
      displayName: displayName.trim(),
      bio: null,
      avatarId: null,
      role: UserRole.user,
      status: UserStatus.active,
      createdAt: DateTime.now(),
    );
    return _currentUser;
  }

  @override
  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final normalized = email.trim().toLowerCase();

    if (normalized == 'user@cirvia.vn' && password == 'User@Cirvia2026!') {
      return AuthSessionModel(
        token: 'mock-mobile-user-jwt',
        user: _currentUser,
      );
    }

    if (normalized == 'admin@cirvia.vn' && password == 'Admin@Cirvia2026!') {
      return AuthSessionModel(
        token: 'mock-mobile-admin-jwt',
        user: UserModel(
          id: 99,
          email: 'admin@cirvia.vn',
          displayName: 'Admin User',
          role: UserRole.admin,
          status: UserStatus.active,
          createdAt: DateTime.now(),
        ),
      );
    }

    throw ApiException('Email hoặc mật khẩu không đúng',
        code: 'BAD_CREDENTIALS', statusCode: 401);
  }

  @override
  Future<UserModel> getCurrentUser() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return _currentUser;
  }

  @override
  Future<void> logout() async {
    await Future.delayed(const Duration(milliseconds: 100));
  }

  @override
  Future<HealthModel> checkHealth() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return const HealthModel(status: 'UP', application: 'Cirvia');
  }
}
