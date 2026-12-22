import { httpClient } from '@/core/http/client'
import { apiOnly, requireContentSuccess } from '@/shared/data/content-api'
import type {
  AdminDecision,
  Appeal,
  AppealFilter,
  AppealStatistics,
  Case,
  Command,
  EnforcementRepository,
  Page,
  Target
} from '../domain/enforcement'

const path = (t: Target) =>
  t.type === 'POST'
    ? `/admin/posts/${t.id}/enforcement`
    : `/admin/posts/${t.postId}/comments/${t.id}/enforcement`

export class EnforcementApiRepository implements EnforcementRepository {
  private async get<T>(url: string, params?: object): Promise<T> {
    apiOnly()
    const r = await httpClient.get<T>(url, { params, validateStatus: () => true })
    requireContentSuccess(r)
    return r.data
  }

  private async post<T>(url: string, body: object): Promise<T> {
    apiOnly()
    const r = await httpClient.post<T>(url, body, { validateStatus: () => true })
    requireContentSuccess(r)
    return r.data
  }

  current(t: Target) {
    return this.get<Case>(path(t))
  }

  history(t: Target, page: number) {
    return this.get<Page<AdminDecision>>(`${path(t)}/history`, { page, size: 10 })
  }

  act(t: Target, command: Command) {
    return this.post(path(t), command)
  }

  appeals(status: string, page: number, filter?: AppealFilter) {
    return this.get<Page<Appeal>>('/admin/appeals', {
      status: status || undefined,
      targetType: filter?.targetType || undefined,
      q: filter?.q?.trim() || undefined,
      page,
      size: filter?.size ?? 10
    })
  }

  appealStatistics() {
    return this.get<AppealStatistics>('/admin/appeals/statistics')
  }

  review(id: number, command: Parameters<EnforcementRepository['review']>[1]) {
    return this.post<Appeal>(`/admin/appeals/${id}/review`, command)
  }
}
