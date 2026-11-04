import '../../../../core/network/api_client.dart';
import '../../domain/models/user_model.dart';
import '../../domain/repositories/auth_repository.dart';
import '../dto/auth_dto.dart';
import '../mappers/user_mapper.dart';

class AuthApiRepository implements AuthRepository {
  final ApiClient _apiClient;

  AuthApiRepository(this._apiClient);

  @override
  Future<UserModel> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final response = await _apiClient.post(
      '/auth/register',
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'displayName': displayName.trim(),
      },
    );
    final dto = UserDto.fromJson(response as Map<String, dynamic>);
    return UserMapper.toDomain(dto);
  }

  @override
  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/login',
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    final dto = AuthResponseDto.fromJson(response as Map<String, dynamic>);
    _apiClient.setAuthToken(dto.token);
    return UserMapper.toSessionDomain(dto);
  }

  @override
  Future<UserModel> getCurrentUser() async {
    final response = await _apiClient.get('/auth/me');
    final dto = UserDto.fromJson(response as Map<String, dynamic>);
    return UserMapper.toDomain(dto);
  }

  @override
  Future<void> logout() async {
    try {
      await _apiClient.post('/auth/logout');
    } finally {
      _apiClient.setAuthToken(null);
    }
  }

  @override
  Future<HealthModel> checkHealth() async {
    final response = await _apiClient.get('/health');
    final dto = HealthResponseDto.fromJson(response as Map<String, dynamic>);
    return UserMapper.toHealthDomain(dto);
  }
}
