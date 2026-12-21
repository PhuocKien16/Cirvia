class RegistrationChallenge {
  final String id;
  final String maskedEmail;
  final DateTime serverTime;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final String message;

  const RegistrationChallenge(
      {required this.id,
      required this.maskedEmail,
      required this.serverTime,
      required this.expiresAt,
      required this.resendAvailableAt,
      required this.message});
}
