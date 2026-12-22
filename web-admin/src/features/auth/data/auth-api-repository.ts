import type { AuthRepository } from '../domain/repositories/auth-repository'
import type { AuthSession, HealthStatus, User } from '../domain/models/user'
import { httpClient } from '@/core/http/client'

export class AuthApiRepository implements AuthRepository {
  async login(email: string, password: string): Promise<AuthSession> {
    const response = await httpClient.post<AuthSession>('/auth/login', { email, password })
    return response.data
  }

  async getCurrentUser(): Promise<User> {
    const response = await httpClient.get<User>('/auth/me')
    return response.data
  }

  async logout(token: string): Promise<void> {
    await httpClient.post('/auth/logout', undefined, { headers: { Authorization: 'Bearer ' + token } })
  }

  async checkHealth(): Promise<HealthStatus> {
    const response = await httpClient.get<HealthStatus>('/health')
    return response.data
  }
}

