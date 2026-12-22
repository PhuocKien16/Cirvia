import type { LocationQuery } from 'vue-router'
import {
  reportReasons,
  reportStates,
  type ReportReason,
  type ReportsQuery,
  type ReportTarget
} from '../domain/report'

export function readReportsQuery(query: LocationQuery): ReportsQuery {
  const integer = (value: unknown) =>
    typeof value === 'string' && /^\d+$/.test(value) && Number.isSafeInteger(Number(value))
      ? Number(value)
      : undefined
  const page = integer(query.page)
  const size = integer(query.size)
  const rawType = query.targetType ?? query.type
  const targetType: ReportTarget | undefined =
    rawType === 'POST' || rawType === 'COMMENT' ? rawType : undefined
  const reason: ReportReason | undefined = reportReasons.some(
    (option) => option.value === query.reason
  )
    ? (query.reason as ReportReason)
    : undefined
  const q =
    typeof query.q === 'string' && query.q.trim()
      ? query.q.trim().slice(0, 120)
      : undefined

  return {
    page: page != null && page <= 1_000_000 ? page : 0,
    size: [5, 10, 20, 50].includes(size ?? 0) ? size! : 10,
    state: reportStates.some((option) => option.value === query.state)
      ? (query.state as ReportsQuery['state'])
      : null,
    ...(targetType ? { targetType } : {}),
    ...(reason ? { reason } : {}),
    ...(q ? { q } : {})
  }
}
