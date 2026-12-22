import { AppError } from '@/core/errors/app-error'
import { httpClient } from '@/core/http/client'
import { env } from '@/core/config/env'
import type { ContentPage, ContentQuery, ContentRow } from '@/shared/domain/content-page'

export function record(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}
export function invalid(): never { throw new AppError('Dữ liệu nội dung trả về không hợp lệ. Hãy làm mới để đối chiếu.', 'INVALID_RESPONSE') }
export const positive = (value: unknown): value is number => Number.isSafeInteger(value) && Number(value) > 0
export const nonNegative = (value: unknown): value is number => Number.isSafeInteger(value) && Number(value) >= 0
export function optionalText(value: unknown): string | null {
  if (value == null) return null
  if (typeof value !== 'string') return invalid()
  return value
}
export function parseContentRow(value: unknown): ContentRow {
  if (!record(value) || !positive(value.id) || !positive(value.authorId) || typeof value.text !== 'string' ||
    typeof value.authorDisplayName !== 'string' || !['PUBLISHED', 'HIDDEN', 'DELETED'].includes(String(value.visibility))) return invalid()
  return { id: value.id, authorId: value.authorId, authorDisplayName: value.authorDisplayName,
    authorAvatarId: optionalText(value.authorAvatarId), text: value.text,
    createdAt: optionalText(value.createdAt), visibility: value.visibility as ContentRow['visibility'] }
}
export function parseContentPage<T extends { id: number }>(value: unknown, parse: (item: unknown) => T, query: Pick<ContentQuery, 'page' | 'size'>): ContentPage<T> {
  if (!record(value) || !Array.isArray(value.content) || !Number.isSafeInteger(value.totalElements) || Number(value.totalElements) < 0 ||
    value.number !== query.page || value.size !== query.size || value.totalPages !== Math.ceil(Number(value.totalElements) / query.size)) return invalid()
  const content = value.content.map(parse)
  if (content.length > query.size || new Set(content.map(item => item.id)).size !== content.length ||
    (query.page < Number(value.totalPages) && content.length !== Math.min(query.size, Number(value.totalElements) - query.page * query.size))) return invalid()
  return { content, totalElements: Number(value.totalElements), totalPages: Number(value.totalPages), number: query.page, size: query.size }
}
export function apiOnly() {
  if (env.dataMode !== 'api') throw new AppError('Quản trị nội dung cần kết nối API thật (VITE_DATA_MODE=api).', 'API_REQUIRED')
}
export function requireContentSuccess(response: { status: number; data: unknown }) {
  if ([401, 403].includes(response.status)) throw new AppError('Phiên đăng nhập không còn quyền quản trị. Vui lòng đăng nhập lại.', 'FORBIDDEN')
  if (response.status === 404) throw new AppError('Nội dung không tồn tại hoặc API quản trị chưa được nạp trên máy chủ. Hãy làm mới sau khi backend cập nhật.', 'NOT_FOUND')
  if (response.status < 200 || response.status >= 300) throw new AppError(
    record(response.data) && typeof response.data.message === 'string' ? response.data.message : 'Máy chủ chưa hoàn tất yêu cầu. Vui lòng thử lại.', 'CONTENT_REQUEST_FAILED')
}
export function contentParams(query: ContentQuery) {
  return { page: query.page, size: query.size, q: query.q || undefined, visibility: query.visibility || undefined, postId: query.postId }
}
export async function supportsContentDelete(path: string) {
  apiOnly()
  const api = new URL(env.apiBaseUrl, window.location.origin)
  const response = await httpClient.get<unknown>(new URL('/v3/api-docs', api).href, { validateStatus: () => true })
  return response.status === 200 && record(response.data) && record(response.data.paths) &&
    record(response.data.paths[path]) && record(response.data.paths[path].delete)
}
