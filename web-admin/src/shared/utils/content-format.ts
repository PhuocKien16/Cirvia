import { env } from '@/core/config/env'
import type { ContentVisibility } from '@/features/posts/domain/post'

export function safeMediaUrl(value: string): string | undefined {
  if (!value.trim()) return undefined
  try {
    const api = new URL(env.apiBaseUrl, window.location.origin)
    const url = new URL(value, api.origin)
    return ['http:', 'https:'].includes(url.protocol) && !url.username && !url.password ? url.href : undefined
  } catch { return undefined }
}
export function contentDate(value: string | null) {
  const date = value ? new Date(value) : null
  return date && Number.isFinite(date.getTime())
    ? new Intl.DateTimeFormat('vi-VN', { dateStyle: 'medium', timeStyle: 'short' }).format(date)
    : 'Chưa có thông tin'
}
export const visibilityOptions: { label: string; value: ContentVisibility | null }[] = [
  { label: 'Tất cả trạng thái', value: null },
  { label: 'Đang hiển thị', value: 'PUBLISHED' },
  { label: 'Đã ẩn', value: 'HIDDEN' },
  { label: 'Đã xóa', value: 'DELETED' }
]
export function visibilityLabel(value: ContentVisibility) {
  return visibilityOptions.find(option => option.value === value)?.label ?? value
}
