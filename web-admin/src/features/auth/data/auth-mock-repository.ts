import type { AuthRepository } from '../domain/repositories/auth-repository'
import type { AuthSession, HealthStatus, User } from '../domain/models/user'
import { AppError } from '@/core/errors/app-error'

export class AuthMockRepository implements AuthRepository {
  private mockUser: User = {
    id: 1,
    email: 'admin@cirvia.vn',
    displayName: 'Quản trị viên Cirvia',
    bio: 'Hệ thống Quản trị Cirvia Admin',
    avatarId: null,
    role: 'ADMIN',
    status: 'ACTIVE',
    createdAt: new Date().toISOString()
  }

  async login(email: string, password: string): Promise<AuthSession> {
    await new Promise((r) => setTimeout(r, 400)) // simulate network latency
    const normalized = email.trim().toLowerCase()

    if (normalized === 'admin@cirvia.vn' && password === 'Admin@Cirvia2026!') {
      return {
        token: 'mock-admin-jwt-token-xyz',
        user: this.mockUser
      }
    }

    if (normalized === 'user@cirvia.vn' && password === 'User@Cirvia2026!') {
      return {
        token: 'mock-user-jwt-token-abc',
        user: {
          id: 2,
          email: 'user@cirvia.vn',
          displayName: 'Người dùng Thử nghiệm',
          role: 'USER',
          status: 'ACTIVE',
          createdAt: new Date().toISOString()
        }
      }
    }

    throw new AppError('Email hoặc mật khẩu không chính xác', 'BAD_CREDENTIALS')
  }

  async getCurrentUser(): Promise<User> {
    await new Promise((r) => setTimeout(r, 200))
    return this.mockUser
  }

  async logout(): Promise<void> {
    await new Promise((r) => setTimeout(r, 100))
  }

  async checkHealth(): Promise<HealthStatus> {
    await new Promise((r) => setTimeout(r, 150))
    return {
      status: 'UP',
      application: 'Cirvia'
    }
  }
}

