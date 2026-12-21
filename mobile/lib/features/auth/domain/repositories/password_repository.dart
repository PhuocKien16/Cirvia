import '../models/password_recovery_challenge.dart';

abstract class PasswordRepository {
  Future<PasswordRecoveryChallenge> requestPasswordReset(String email);
  Future<PasswordRecoveryChallenge> resendPasswordReset(String requestId);
  Future<PasswordResetGrant> verifyPasswordReset(
      {required String requestId, required String otp});
  Future<void> resetPassword(
      {required String resetToken, required String newPassword});
  Future<void> changePassword(
      {required String currentPassword, required String newPassword});
}
