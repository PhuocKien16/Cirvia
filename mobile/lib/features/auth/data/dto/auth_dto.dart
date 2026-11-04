class UserDto {
  final int id;
  final String email;
  final String displayName;
  final String? bio;
  final String? avatarId;
  final String role;
  final String status;
  final String? createdAt;

  UserDto({
    required this.id,
    required this.email,
    required this.displayName,
    this.bio,
    this.avatarId,
    required this.role,
    required this.status,
    this.createdAt,
  });

  factory UserDto.fromJson(Map<String, dynamic> json) {
    return UserDto(
      id: json['id'] as int,
      email: json['email'] as String,
      displayName: json['displayName'] as String,
      bio: json['bio'] as String?,
      avatarId: json['avatarId'] as String?,
      role: json['role'] as String? ?? 'USER',
      status: json['status'] as String? ?? 'ACTIVE',
      createdAt: json['createdAt'] as String?,
    );
  }
}

class AuthResponseDto {
  final String token;
  final UserDto user;

  AuthResponseDto({required this.token, required this.user});

  factory AuthResponseDto.fromJson(Map<String, dynamic> json) {
    return AuthResponseDto(
      token: json['token'] as String,
      user: UserDto.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}

class HealthResponseDto {
  final String status;
  final String application;

  HealthResponseDto({required this.status, required this.application});

  factory HealthResponseDto.fromJson(Map<String, dynamic> json) {
    return HealthResponseDto(
      status: json['status'] as String? ?? 'UNKNOWN',
      application: json['application'] as String? ?? 'Cirvia',
    );
  }
}
