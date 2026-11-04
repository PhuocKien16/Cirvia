import '../models/user_model.dart';

abstract class AuthRepository {
  Future<UserModel> register({
    required String email,
    required String password,
    required String displayName,
  });

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  });

  Future<UserModel> getCurrentUser();

  Future<void> logout();

  Future<HealthModel> checkHealth();
}
