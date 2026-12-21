import { httpClient } from '@/core/http/client'
import { apiOnly, invalid, record, requireContentSuccess } from '@/shared/data/content-api'
import { validActivityQuery, type ActivityQuery, type DashboardActivity, type DashboardActivityRepository } from '../domain/dashboard-activity'

export function parseDashboardActivity(value: unknown, query: ActivityQuery): DashboardActivity {
  const count = (n: unknown) => Number.isSafeInteger(n) && Number(n) >= 0
  const instant = (n: unknown): n is string => typeof n === 'string' && n.endsWith('Z') && Number.isFinite(Date.parse(n))
  if (!validActivityQuery(query) || !record(value) || value.mode !== query.mode || value.timezone !== 'Asia/Ho_Chi_Minh' ||
      value.granularity !== ({ DAY: 'HOUR', MONTH: 'DAY', YEAR: 'MONTH' }[query.mode]) ||
      !instant(value.startInclusive) || !instant(value.endExclusive) || value.startInclusive >= value.endExclusive ||
      typeof value.resolvedReportsComplete !== 'boolean' || !count(value.unbucketedResolvedReports) ||
      value.resolvedReportsComplete !== (value.unbucketedResolvedReports === 0) || !Array.isArray(value.buckets)) return invalid()
  // formatToParts avoids relying on locale date ordering for the selected calendar period.
  const parts = new Intl.DateTimeFormat('en', { timeZone: value.timezone, year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date(value.startInclusive))
  const get = (kind: string) => parts.find(p => p.type === kind)!.value
  const selected = `${get('year')}-${get('month')}-${get('day')}`
  if (selected.slice(0, query.period.length) !== query.period) return invalid()
  const [year, month] = query.period.split('-').map(Number)
  const length = query.mode === 'YEAR' ? 12 : query.mode === 'MONTH' ? new Date(Date.UTC(year, month, 0)).getUTCDate() : (Date.parse(value.endExclusive) - Date.parse(value.startInclusive)) / 3600000
  if (value.buckets.length !== length || length < 1 || length > 31) return invalid()
  let previous = -Infinity
  for (const b of value.buckets) {
    if (!record(b) || !instant(b.start) || Date.parse(b.start) <= previous || Date.parse(b.start) < Date.parse(value.startInclusive) ||
        Date.parse(b.start) >= Date.parse(value.endExclusive) || typeof b.label !== 'string' ||
        !count(b.newPosts) || !count(b.newReports) || (value.resolvedReportsComplete ? !count(b.resolvedReports) : b.resolvedReports !== null)) return invalid()
    previous = Date.parse(b.start)
  }
  if (value.buckets[0].start !== value.startInclusive) return invalid()
  return value as unknown as DashboardActivity
}
export class DashboardActivityApiRepository implements DashboardActivityRepository {
  async activity(query: ActivityQuery) {
    apiOnly()
    const response = await httpClient.get<unknown>('/admin/dashboard/activity', { params: query, validateStatus: () => true })
    requireContentSuccess(response)
    return parseDashboardActivity(response.data, query)
  }
}
