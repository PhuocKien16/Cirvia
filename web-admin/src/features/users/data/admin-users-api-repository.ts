import { httpClient } from '@/core/http/client'
import { env } from '@/core/config/env'
import { AppError } from '@/core/errors/app-error'
import type { AdminUser, AdminUsersRepository } from '../domain/admin-user'
import type { UserStatus } from '@/features/auth/domain/models/user'

function record(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

export function parseAdminUser(value: unknown): AdminUser {
  if (!record(value) || !Number.isSafeInteger(value.id) || Number(value.id) < 1 ||
    typeof value.email !== 'string' || typeof value.displayName !== 'string' ||
    !['ADMIN', 'USER'].includes(String(value.role)) || !['ACTIVE', 'SUSPENDED'].includes(String(value.status)) ||
    (value.createdAt != null && typeof value.createdAt !== 'string') ||
    (value.bio != null && typeof value.bio !== 'string') ||
    (value.avatarId != null && typeof value.avatarId !== 'string')) {
    throw new AppError('Dữ liệu người dùng trả về không hợp lệ. Vui lòng làm mới.', 'INVALID_RESPONSE')
  }
  // Explicit projection: never carry password/session/OTP fields into UI state.
  return {
    id: value.id as number, email: value.email, displayName: value.displayName,
    role: value.role as AdminUser['role'], status: value.status as AdminUser['status'],
    createdAt: (value.createdAt as string | null) ?? null,
    bio: (value.bio as string | null) ?? null, avatarId: (value.avatarId as string | null) ?? null
  }
}

function requireApi() {
  if (env.dataMode !== 'api') throw new AppError('T22 cần kết nối API thật. Hãy bật VITE_DATA_MODE=api.', 'API_REQUIRED')
}

function requireSuccess(response: { status: number; data: unknown }) {
  if (response.status === 401 || response.status === 403) {
    throw new AppError('Phiên đăng nhập không còn quyền quản trị. Vui lòng đăng nhập lại.', 'FORBIDDEN')
  }
  if (response.status < 200 || response.status >= 300) {
    const message = record(response.data) && typeof response.data.message === 'string'
      ? response.data.message : 'Không thể hoàn tất yêu cầu. Vui lòng thử lại.'
    throw new AppError(message, 'ADMIN_REQUEST_FAILED')
  }
}

export class AdminUsersApiRepository implements AdminUsersRepository {
  async list(): Promise<AdminUser[]> {
    requireApi()
    // Keep the shared client/auth/timeout; preserve HTTP status for empty legacy 403 bodies.
    const response = await httpClient.get<unknown>('/admin/users', { validateStatus: () => true })
    requireSuccess(response)
    if (!Array.isArray(response.data)) throw new AppError('Máy chủ chưa trả về danh sách người dùng đầy đủ.', 'INVALID_RESPONSE')
    const users = response.data.map(parseAdminUser)
    if (new Set(users.map(user => user.id)).size !== users.length) throw new AppError('Danh sách có mã người dùng trùng lặp.', 'INVALID_RESPONSE')
    return users
  }

  async supportsStatusChange(): Promise<boolean> {
    requireApi()
    // Existing public OpenAPI describes the running server, including after deployment.
    const apiRoot = new URL(env.apiBaseUrl, window.location.origin)
    const response = await httpClient.get<unknown>(new URL('/v3/api-docs', apiRoot).href, { validateStatus: () => true })
    if (response.status !== 200 || !record(response.data) || !record(response.data.paths)) return false
    const path = response.data.paths['/api/v1/admin/users/{id}/status']
    return record(path) && record(path.patch)
  }

  async updateStatus(id: number, status: UserStatus): Promise<AdminUser> {
    requireApi()
    const response = await httpClient.patch<unknown>(`/admin/users/${id}/status`, { status }, { validateStatus: () => true })
    requireSuccess(response)
    const user = parseAdminUser(response.data)
    if (user.id !== id || user.status !== status || user.role !== 'USER') {
      throw new AppError('Chưa xác nhận được kết quả thay đổi. Hãy làm mới danh sách để đối chiếu.', 'INVALID_RESPONSE')
    }
    return user
  }
}
