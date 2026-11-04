export type UserRole = 'USER' | 'ADMIN'
export type UserStatus = 'ACTIVE' | 'SUSPENDED'

export interface User {
  id: number
  email: string
  displayName: string
  bio?: string | null
  avatarId?: string | null
  role: UserRole
  status: UserStatus
  createdAt: string
}

export interface AuthSession {
  token: string
  user: User
}

export interface HealthStatus {
  status: 'UP' | 'DOWN'
  application: string
}

