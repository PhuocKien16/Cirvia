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

  UserModel copyWith({
    int? id,
    String? email,
    String? displayName,
    String? bio,
    String? avatarId,
    UserRole? role,
    UserStatus? status,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      bio: bio ?? this.bio,
      avatarId: avatarId ?? this.avatarId,
      role: role ?? this.role,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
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
