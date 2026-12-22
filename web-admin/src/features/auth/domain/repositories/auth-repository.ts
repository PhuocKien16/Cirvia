import type { AuthSession, HealthStatus, User } from '../models/user'

export interface AuthRepository {
  login(email: string, password: string): Promise<AuthSession>
  getCurrentUser(): Promise<User>
  logout(token: string): Promise<void>
  checkHealth(): Promise<HealthStatus>
}

