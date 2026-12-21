import { afterEach, describe, expect, it, vi } from 'vitest'
import { createSSRApp, ref } from 'vue'
import { renderToString } from '@vue/server-renderer'
import PrimeVue from 'primevue/config'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { DashboardActivityApiRepository, parseDashboardActivity } from '../src/features/dashboard/data/dashboard-activity-api-repository'
import { createDashboardActivityState } from '../src/features/dashboard/application/dashboard-activity-state'
import { activityScale, activityTooltip, validActivityQuery, vietnamToday, type ActivityQuery, type DashboardActivity } from '../src/features/dashboard/domain/dashboard-activity'
import ActivityChart from '../src/features/dashboard/presentation/components/ActivityChart.vue'

const day: ActivityQuery = { mode: 'DAY', period: '2026-11-22' }
function fixture(query: ActivityQuery = day): DashboardActivity {
  const start = new Date(`${query.mode === 'YEAR' ? query.period + '-01-01' : query.mode === 'MONTH' ? query.period + '-01' : query.period}T00:00:00+07:00`)
  const count = query.mode === 'DAY' ? 24 : query.mode === 'YEAR' ? 12 : new Date(Date.UTC(Number(query.period.slice(0, 4)), Number(query.period.slice(5, 7)), 0)).getUTCDate()
  const buckets = Array.from({ length: count }, (_, i) => {
    const date = new Date(start)
    if (query.mode === 'DAY') date.setUTCHours(date.getUTCHours() + i)
    else if (query.mode === 'MONTH') date.setUTCDate(date.getUTCDate() + i)
    const at = query.mode === 'YEAR' ? new Date(`${query.period}-${String(i + 1).padStart(2, '0')}-01T00:00:00+07:00`) : date
    return { start: at.toISOString().replace('.000Z', 'Z'), label: query.mode === 'DAY' ? `${String(i).padStart(2, '0')}:00` : String(i + 1), newPosts: 0, newReports: 0, resolvedReports: 0 }
  })
  const end = new Date(start)
  if (query.mode === 'DAY') end.setUTCDate(end.getUTCDate() + 1)
  else if (query.mode === 'MONTH') end.setUTCDate(end.getUTCDate() + count)
  else { end.setUTCFullYear(end.getUTCFullYear() + 1) }
  return { mode: query.mode, timezone: 'Asia/Ho_Chi_Minh', startInclusive: buckets[0].start, endExclusive: end.toISOString().replace('.000Z', 'Z'),
    granularity: { DAY: 'HOUR', MONTH: 'DAY', YEAR: 'MONTH' }[query.mode] as DashboardActivity['granularity'],
    resolvedReportsComplete: true, unbucketedResolvedReports: 0, buckets }
}
afterEach(() => vi.restoreAllMocks())
describe('Dashboard actual activity API contract', () => {
  it('defaults by Vietnam calendar across UTC midnight and year boundary', () => {
    expect(vietnamToday(new Date('2026-12-31T18:00:00Z'))).toBe('2027-01-01')
    const state = createDashboardActivityState({ activity: vi.fn() }, ref(null), new Date('2026-12-31T18:00:00Z'))
    expect(state.selection.value).toEqual({ mode: 'DAY', period: '2027-01-01' }); state.dispose()
  })
  it('validates real calendar periods, leap day, future year and excludes custom', () => {
    expect(validActivityQuery({ mode: 'DAY', period: '2024-02-29' })).toBe(true)
    for (const query of [{ mode: 'DAY', period: '2026-02-29' }, { mode: 'MONTH', period: '2026-13' }, { mode: 'YEAR', period: '1e3' }, { mode: 'CUSTOM', period: '2026' }] as ActivityQuery[]) expect(validActivityQuery(query)).toBe(false)
    expect(validActivityQuery({ mode: 'YEAR', period: '2100' })).toBe(true)
  })
  it.each([day, { mode: 'MONTH', period: '2024-02' }, { mode: 'YEAR', period: '2026' }] as ActivityQuery[])('accepts zero-filled $mode buckets from the server', query => {
    const data = fixture(query); expect(parseDashboardActivity(data, query)).toEqual(data)
  })
  it('rejects malformed, duplicate/out-of-period buckets, negative values and wrong mode', () => {
    const data = fixture()
    for (const changed of [{ ...data, mode: 'YEAR' }, { ...data, buckets: data.buckets.slice(1) },
      { ...data, buckets: data.buckets.map((b, i) => i === 1 ? { ...b, start: data.buckets[0].start } : b) },
      { ...data, buckets: data.buckets.map((b, i) => i === 1 ? { ...b, newReports: -1 } : b) }]) expect(() => parseDashboardActivity(changed, day)).toThrow(AppError)
  })
  it('keeps missing-resolution data unavailable instead of filling fabricated zeros', () => {
    const data = fixture(); data.resolvedReportsComplete = false; data.unbucketedResolvedReports = 2
    data.buckets = data.buckets.map(b => ({ ...b, resolvedReports: null }))
    expect(parseDashboardActivity(data, day).buckets[0].resolvedReports).toBeNull()
    expect(activityTooltip(data, data.buckets[0])).toContain('Báo cáo đã xử lý: Chưa đủ dữ liệu')
  })
  it('uses exactly the approved API and query parameters, without client-side data fabrication', async () => {
    const get = vi.spyOn(httpClient, 'get').mockResolvedValue({ status: 200, data: fixture() })
    expect(await new DashboardActivityApiRepository().activity(day)).toEqual(fixture())
    expect(get).toHaveBeenCalledWith('/admin/dashboard/activity', { params: day, validateStatus: expect.any(Function) })
  })
})
describe('Dashboard period changes, failure and session isolation', () => {
  it('fetches each mode and selected period without page reload; keeps each mode selection', async () => {
    const repository = { activity: vi.fn(async (q: ActivityQuery) => fixture(q)) }, state = createDashboardActivityState(repository, ref('admin-A'), new Date('2026-11-22T01:00:00Z'))
    await state.load(); state.selectMode('MONTH'); await state.load(); state.setPeriod('2024-02'); await state.load()
    expect(state.data.value?.buckets).toHaveLength(29)
    state.selectMode('YEAR'); await state.load(); expect(state.data.value?.buckets).toHaveLength(12)
    state.selectMode('MONTH'); await state.load(); expect(state.selection.value.period).toBe('2024-02')
    expect(repository.activity).toHaveBeenCalledTimes(5); state.dispose()
  })
  it('discards late responses for an old period and for logout', async () => {
    let finish!: (value: DashboardActivity) => void
    const repository = { activity: vi.fn().mockImplementationOnce(() => new Promise<DashboardActivity>(r => { finish = r })).mockImplementation(async (q: ActivityQuery) => fixture(q)) }
    const session = ref<string | null>('admin-A'), state = createDashboardActivityState(repository, session)
    const old = state.load(); state.selectMode('YEAR'); await state.load(); finish(fixture()); await old
    expect(state.data.value?.mode).toBe('YEAR')
    session.value = null; expect(state.data.value).toBeNull(); expect(state.loading.value).toBe(false); state.dispose()
  })
  it('clears stale bars on errors and retries, with no requests without an admin session', async () => {
    const repository = { activity: vi.fn().mockRejectedValueOnce(new AppError('Offline', 'NETWORK_ERROR')).mockResolvedValue(fixture()) }
    const session = ref<string | null>(null), state = createDashboardActivityState(repository, session)
    await state.load(); expect(repository.activity).not.toHaveBeenCalled()
    session.value = 'admin'; await state.load(); expect(state.error.value).toContain('thử lại'); expect(state.data.value).toBeNull()
    await state.load(); expect(state.error.value).toBeNull(); expect(state.data.value).not.toBeNull(); state.dispose()
  })
})
describe('Grouped column rendering', () => {
  async function render(data: DashboardActivity | null, loading = false, error: string | null = null) {
    return renderToString(createSSRApp(ActivityChart, { selection: day, data, loading, error }).use(PrimeVue))
  }
  it('renders axes for a real zero range, exactly three modes and the approved series', async () => {
    const html = await render(fixture())
    expect(html).toContain('<svg'); expect(html).toContain('Các số liệu hiện tại bằng 0')
    for (const label of ['Bài viết mới', 'Báo cáo mới', 'Báo cáo đã xử lý', 'Ngày', 'Tháng', 'Năm']) expect(html).toContain(label)
    expect(html).not.toContain('Tùy chỉnh'); expect(html).not.toContain('Thống kê theo ngày chưa sẵn sàng')
    expect(activityScale(fixture()).ticks).toEqual([0, 1, 2, 3, 4])
  })
  it('renders actual positive bars and a tooltip with precise date plus all three counts', async () => {
    const data = fixture(); data.buckets[0] = { ...data.buckets[0], newPosts: 7, newReports: 3, resolvedReports: 1 }
    const html = await render(data); expect(html).toContain('22/11/2026'); expect(html).toContain('Bài viết mới: 7'); expect(html).toContain('Báo cáo mới: 3'); expect(html).toContain('Báo cáo đã xử lý: 1')
    const scale = activityScale(data); expect(scale.max).toBeGreaterThanOrEqual(7); expect(scale.ticks.every(Number.isInteger)).toBe(true)
  })
  it('offers retry for failure, loading state, and never shows stale bars', async () => {
    expect(await render(null, true)).toContain('Đang tải biểu đồ')
    const failure = await render(null, false, 'Mất kết nối'); expect(failure).toContain('Thử lại'); expect(failure).not.toContain('<svg')
  })
})
