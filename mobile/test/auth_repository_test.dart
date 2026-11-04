import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_mock_repository.dart';
import 'package:cirvia_mobile/features/auth/domain/models/user_model.dart';

void main() {
  group('AuthMockRepository Tests', () {
    late AuthMockRepository repository;

    setUp(() {
      repository = AuthMockRepository();
    });

    test('health check returns UP for Cirvia application', () async {
      final health = await repository.checkHealth();
      expect(health.status, 'UP');
      expect(health.application, 'Cirvia');
    });

    test('valid user login returns session with USER role', () async {
      final session = await repository.login(
        email: 'user@cirvia.vn',
        password: 'User@Cirvia2026!',
      );
      expect(session.user.email, 'user@cirvia.vn');
      expect(session.user.role, UserRole.user);
      expect(session.token.isNotEmpty, true);
    });

    test('admin login returns session with ADMIN role', () async {
      final session = await repository.login(
        email: 'admin@cirvia.vn',
        password: 'Admin@Cirvia2026!',
      );
      expect(session.user.email, 'admin@cirvia.vn');
      expect(session.user.role, UserRole.admin);
    });

    test('invalid login throws exception', () async {
      expect(
        () => repository.login(email: 'wrong@cirvia.vn', password: 'bad'),
        throwsException,
      );
    });
  });
}

