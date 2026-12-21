import '../../../../core/network/api_client.dart';
import '../../domain/models/user_model.dart';
import '../../domain/models/registration_challenge.dart';
import '../../domain/repositories/auth_repository.dart';
import '../dto/auth_dto.dart';
import '../mappers/user_mapper.dart';

class AuthApiRepository implements AuthRepository {
  static const _registrationMailTimeout = Duration(seconds: 45);
  final ApiClient _apiClient;

  AuthApiRepository(this._apiClient);

  @override
  Future<RegistrationChallenge> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final response = await _apiClient.post(
      '/auth/register',
      timeout: _registrationMailTimeout,
      body: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'displayName': displayName.trim(),
      },
    );
    return _challenge(response as Map<String, dynamic>);
  }

  RegistrationChallenge _challenge(Map<String, dynamic> json) =>
      RegistrationChallenge(
          id: json['registrationId'] as String,
          maskedEmail: json['maskedEmail'] as String,
          serverTime: DateTime.parse(json['serverTime'] as String),
          expiresAt: DateTime.parse(json['expiresAt'] as String),
          resendAvailableAt:
              DateTime.parse(json['resendAvailableAt'] as String),
          message: json['message'] as String);

  @override
  Future<void> verifyRegistration(
      {required String registrationId, required String otp}) async {
    await _apiClient.post('/auth/register/verify',
        body: {'registrationId': registrationId, 'otp': otp});
  }

  @override
  Future<RegistrationChallenge> resendRegistrationOtp(
          String registrationId) async =>
      _challenge(await _apiClient.post('/auth/register/resend-otp',
          body: {'registrationId': registrationId},
          timeout: _registrationMailTimeout) as Map<String, dynamic>);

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
    // Capture the bearer before AuthController erases local credentials.
    // The acknowledgement remains relevant after the local session has ended.
    await _apiClient.post('/auth/logout', sessionBound: false);
  }

  @override
  Future<HealthModel> checkHealth() async {
    final response = await _apiClient.get('/health');
    final dto = HealthResponseDto.fromJson(response as Map<String, dynamic>);
    return UserMapper.toHealthDomain(dto);
  }
}
