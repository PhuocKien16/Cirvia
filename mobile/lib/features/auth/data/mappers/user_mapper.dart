import '../../domain/models/user_model.dart';
import '../dto/auth_dto.dart';

class UserMapper {
  static UserModel toDomain(UserDto dto) {
    return UserModel(
      id: dto.id,
      email: dto.email,
      displayName: dto.displayName,
      bio: dto.bio,
      avatarId: dto.avatarId,
      role: dto.role.toUpperCase() == 'ADMIN' ? UserRole.admin : UserRole.user,
      status: dto.status.toUpperCase() == 'SUSPENDED'
          ? UserStatus.suspended
          : UserStatus.active,
      createdAt:
          dto.createdAt != null ? DateTime.tryParse(dto.createdAt!) : null,
    );
  }

  static AuthSessionModel toSessionDomain(AuthResponseDto dto) {
    return AuthSessionModel(
      token: dto.token,
      user: toDomain(dto.user),
    );
  }

  static HealthModel toHealthDomain(HealthResponseDto dto) {
    return HealthModel(
      status: dto.status,
      application: dto.application,
    );
  }
}
