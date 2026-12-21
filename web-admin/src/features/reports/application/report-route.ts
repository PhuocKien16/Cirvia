import type { LocationQuery } from 'vue-router'
import { reportStates, type ReportsQuery } from '../domain/report'
export function readReportsQuery(query: LocationQuery): ReportsQuery {
  const integer = (value: unknown) => typeof value === 'string' && /^\d+$/.test(value) && Number.isSafeInteger(Number(value)) ? Number(value) : undefined
  const page = integer(query.page), size = integer(query.size)
  return { page: page != null && page <= 1_000_000 ? page : 0, size: [5, 10, 20, 50].includes(size ?? 0) ? size! : 10,
    state: reportStates.some(option => option.value === query.state) ? query.state as ReportsQuery['state'] : null }
}
