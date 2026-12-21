import type { UserRole, UserStatus } from '@/features/auth/domain/models/user'

export interface AdminUser {
  id: number
  displayName: string
  email: string
  bio: string | null
  avatarId: string | null
  role: UserRole
  status: UserStatus
  createdAt: string | null
}

export interface AdminUsersRepository {
  list(): Promise<AdminUser[]>
  supportsStatusChange(): Promise<boolean>
  updateStatus(id: number, status: UserStatus): Promise<AdminUser>
}

export function filterUsers(users: AdminUser[], query: string, status: UserStatus | null) {
  const normalize = (value: string) => value.normalize('NFD').replace(/\p{M}/gu, '').toLocaleLowerCase('vi')
  const keyword = normalize(query.trim())
  return users.filter(user => (!status || user.status === status) &&
    (!keyword || normalize(`${user.id} ${user.displayName} ${user.email}`).includes(keyword)))
}

export function userStatistics(users: AdminUser[]) {
  return {
    total: users.length,
    active: users.filter(user => user.status === 'ACTIVE').length,
    suspended: users.filter(user => user.status === 'SUSPENDED').length,
    admins: users.filter(user => user.role === 'ADMIN').length
  }
}
