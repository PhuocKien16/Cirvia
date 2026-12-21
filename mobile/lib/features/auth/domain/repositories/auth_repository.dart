import '../models/user_model.dart';
import '../models/registration_challenge.dart';

abstract class AuthRepository {
  Future<RegistrationChallenge> register({
    required String email,
    required String password,
    required String displayName,
  });

  Future<void> verifyRegistration(
      {required String registrationId, required String otp});
  Future<RegistrationChallenge> resendRegistrationOtp(String registrationId);

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  });

  Future<UserModel> getCurrentUser();

  Future<void> logout();

  Future<HealthModel> checkHealth();
}
