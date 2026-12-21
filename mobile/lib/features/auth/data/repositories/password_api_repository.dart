import '../../../../core/network/api_client.dart';
import '../../domain/models/password_recovery_challenge.dart';
import '../../domain/repositories/password_repository.dart';

class PasswordApiRepository implements PasswordRepository {
  final ApiClient _api;
  PasswordApiRepository(this._api);

  PasswordRecoveryChallenge _challenge(Map<String, dynamic> json) =>
      PasswordRecoveryChallenge(
          id: json['requestId'] as String,
          serverTime: DateTime.parse(json['serverTime'] as String),
          expiresAt: DateTime.parse(json['expiresAt'] as String),
          resendAvailableAt:
              DateTime.parse(json['resendAvailableAt'] as String),
          message: json['message'] as String);

  @override
  Future<PasswordRecoveryChallenge> requestPasswordReset(String email) async =>
      _challenge(await _api.post('/auth/password/forgot',
          body: {'email': email.trim().toLowerCase()}) as Map<String, dynamic>);
  @override
  Future<PasswordRecoveryChallenge> resendPasswordReset(
          String requestId) async =>
      _challenge(await _api.post('/auth/password/forgot/resend',
          body: {'requestId': requestId}) as Map<String, dynamic>);
  @override
  Future<PasswordResetGrant> verifyPasswordReset(
      {required String requestId, required String otp}) async {
    final json = await _api.post('/auth/password/forgot/verify',
        body: {'requestId': requestId, 'otp': otp}) as Map<String, dynamic>;
    return PasswordResetGrant(
        token: json['resetToken'] as String,
        serverTime: DateTime.parse(json['serverTime'] as String),
        expiresAt: DateTime.parse(json['expiresAt'] as String));
  }

  @override
  Future<void> resetPassword(
      {required String resetToken, required String newPassword}) async {
    await _api.post('/auth/password/reset',
        body: {'resetToken': resetToken, 'newPassword': newPassword});
  }

  @override
  Future<void> changePassword(
      {required String currentPassword, required String newPassword}) async {
    await _api.post('/auth/password/change',
        body: {'currentPassword': currentPassword, 'newPassword': newPassword});
  }
}
