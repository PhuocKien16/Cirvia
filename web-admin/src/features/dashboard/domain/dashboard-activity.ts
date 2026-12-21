export type ActivityMode = 'DAY' | 'MONTH' | 'YEAR'
export interface ActivityQuery { mode: ActivityMode; period: string }
export interface ActivityBucket { start: string; label: string; newPosts: number; newReports: number; resolvedReports: number | null }
export interface DashboardActivity {
  mode: ActivityMode; timezone: 'Asia/Ho_Chi_Minh'; startInclusive: string; endExclusive: string
  granularity: 'HOUR' | 'DAY' | 'MONTH'; resolvedReportsComplete: boolean; unbucketedResolvedReports: number; buckets: ActivityBucket[]
}
export interface DashboardActivityRepository { activity(query: ActivityQuery): Promise<DashboardActivity> }
export const activityModes = [{ value: 'DAY', label: 'Ngày' }, { value: 'MONTH', label: 'Tháng' }, { value: 'YEAR', label: 'Năm' }] as const
export function vietnamToday(now = new Date()) {
  const parts = new Intl.DateTimeFormat('en', { timeZone: 'Asia/Ho_Chi_Minh', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(now)
  const get = (kind: Intl.DateTimeFormatPartTypes) => parts.find(p => p.type === kind)!.value
  return `${get('year')}-${get('month')}-${get('day')}`
}
export function validActivityQuery(query: ActivityQuery) {
  const pattern = { DAY: /^\d{4}-\d{2}-\d{2}$/, MONTH: /^\d{4}-\d{2}$/, YEAR: /^\d{4}$/ }[query.mode]
  if (!pattern?.test(query.period)) return false
  const [year, month = 1, day = 1] = query.period.split('-').map(Number)
  const date = new Date(Date.UTC(year, month - 1, day))
  return year >= 1971 && year <= 9998 && date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day
}
export const activitySeries = [
  { key: 'newPosts', label: 'Bài viết mới', color: 'var(--primary-color)' },
  { key: 'newReports', label: 'Báo cáo mới', color: 'var(--warning-color, #F59E0B)' },
  { key: 'resolvedReports', label: 'Báo cáo đã xử lý', color: 'var(--success-color)' }
] as const
export function activityScale(data: DashboardActivity) {
  const max = Math.max(0, ...data.buckets.flatMap(b => [b.newPosts, b.newReports, b.resolvedReports ?? 0]))
  const raw = Math.max(1, max / 4), magnitude = 10 ** Math.floor(Math.log10(raw))
  const step = [1, 2, 5, 10].map(n => n * magnitude).find(n => n >= raw)!
  return { max: step * 4, ticks: [0, 1, 2, 3, 4].map(n => n * step) }
}
export function activityTooltip(data: DashboardActivity, bucket: ActivityBucket) {
  const date = new Date(bucket.start)
  const exact = new Intl.DateTimeFormat('vi-VN', { timeZone: data.timezone, year: 'numeric', month: '2-digit',
    ...(data.granularity !== 'MONTH' ? { day: '2-digit' as const } : {}),
    ...(data.granularity === 'HOUR' ? { hour: '2-digit' as const, minute: '2-digit' as const, hourCycle: 'h23' as const } : {}) }).format(date)
  return `${exact} · ${activitySeries.map(s => `${s.label}: ${bucket[s.key] === null ? 'Chưa đủ dữ liệu' : bucket[s.key]!.toLocaleString('vi-VN')}`).join(' · ')}`
}
