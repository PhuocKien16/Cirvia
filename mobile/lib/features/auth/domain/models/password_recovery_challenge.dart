class PasswordRecoveryChallenge {
  final String id;
  final DateTime serverTime;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final String message;
  const PasswordRecoveryChallenge(
      {required this.id,
      required this.serverTime,
      required this.expiresAt,
      required this.resendAvailableAt,
      required this.message});
}

class PasswordResetGrant {
  final String token;
  final DateTime serverTime;
  final DateTime expiresAt;
  const PasswordResetGrant(
      {required this.token, required this.serverTime, required this.expiresAt});
  @override
  String toString() => 'PasswordResetGrant[redacted]';
}
