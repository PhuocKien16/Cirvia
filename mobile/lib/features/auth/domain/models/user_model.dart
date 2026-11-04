enum UserRole { user, admin }

enum UserStatus { active, suspended }

class UserModel {
  final int id;
  final String email;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final UserRole role;
  final UserStatus status;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.bio,
    this.avatarId,
    required this.role,
    required this.status,
    this.createdAt,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isActive => status == UserStatus.active;
}

class AuthSessionModel {
  final String token;
  final UserModel user;

  const AuthSessionModel({required this.token, required this.user});
}

class HealthModel {
  final String status;
  final String application;

  const HealthModel({required this.status, required this.application});
}
