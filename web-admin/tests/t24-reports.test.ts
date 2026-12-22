import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { parseReport, ReportsApiRepository } from '../src/features/reports/data/reports-api-repository'
import { createReportsState } from '../src/features/reports/application/reports-state'
import { readReportsQuery } from '../src/features/reports/application/report-route'
import { createReportedPost, unavailableContent } from '../src/features/reports/application/use-reported-post'
import { filterLoadedReports, type ReportRecord, type ReportsQuery, type ReportsRepository } from '../src/features/reports/domain/report'
import type { ContentPage } from '../src/shared/domain/content-page'
import type { PostRecord } from '../src/features/posts/domain/post'

vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const query: ReportsQuery = { page: 0, size: 10, state: null }
const report = (id = 1): ReportRecord => ({ id, reporterId: 5, reporterDisplayName: 'Người gửi thử', targetType: 'POST', targetId: 3,
  targetSnippet: '<script>unsafe</script>', targetAuthorId: 7, targetAuthorDisplayName: 'Tác giả', reason: 'SPAM', detail: null,
  state: 'PENDING', reviewedById: null, reviewedAt: null, resolutionNote: null, createdAt: null })
const page = (rows = [report()], q = query): ContentPage<ReportRecord> => ({ content: rows, totalElements: rows.length, totalPages: rows.length ? 1 : 0, number: q.page, size: q.size })
const statistics = { total: 127, PENDING: 90, REVIEWED: 20, RESOLVED: 12, DISMISSED: 5 }
function deferred<T>() {
  let resolve!: (value: T) => void, reject!: (reason: unknown) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}
const disposers: (() => void)[] = []
function fixture() {
  const repository: ReportsRepository = { list: vi.fn(async () => page()), statistics: vi.fn(async () => statistics) }
  const session = ref<string | null>('admin-A'), state = createReportsState(repository, session)
  disposers.push(state.dispose)
  return { repository, session, state }
}
beforeEach(() => vi.resetAllMocks())
afterEach(() => disposers.splice(0).forEach(dispose => dispose()))

describe('T24 safe existing report contract', () => {
  it('projects only supported fields and rejects unknown or null state/reason', () => {
    expect(parseReport({ ...report(), token: 'not-for-ui', reporterEmail: 'private@example.test' })).toEqual(report())
    for (const state of [null, 'APPROVED', 'REJECTED']) expect(() => parseReport({ ...report(), state })).toThrow(AppError)
    expect(() => parseReport({ ...report(), reason: 'UNKNOWN' })).toThrow(AppError)
    expect(parseReport({ ...report(), targetId: null, targetSnippet: null }).targetId).toBeNull()
  })
  it('sends only supported T34 filters to the server and keeps the loaded-page helper separate', async () => {
    const repository = new ReportsApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: page() })
    await repository.list({ ...query, targetType: 'COMMENT', reason: 'SPAM', q: ' test ', unsupported: 'ignored' } as ReportsQuery)
    expect(httpClient.get).toHaveBeenCalledWith('/admin/reports', expect.objectContaining({ params: { page: 0, size: 10, state: undefined, targetType: 'COMMENT', reason: 'SPAM', q: 'test' } }))
    const subset = filterLoadedReports([report(), { ...report(2), targetType: 'COMMENT' }], 'COMMENT', 'SPAM')
    expect(subset.map(row => row.id)).toEqual([2])
  })
  it('gets global KPI totals from real page metadata rather than loaded row counts', async () => {
    const repository = new ReportsApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 404, data: '' })
    for (const total of [127, 90, 20, 12, 5]) vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200,
      data: { content: [report()], totalElements: total, totalPages: total, number: 0, size: 1 } })
    expect(await repository.statistics()).toEqual(statistics)
    expect(httpClient.get).toHaveBeenNthCalledWith(1, '/admin/reports/statistics', expect.anything())
    expect(httpClient.get).toHaveBeenCalledTimes(6)
    expect(httpClient.get).toHaveBeenLastCalledWith('/admin/reports', expect.objectContaining({ params: { page: 0, size: 1, state: 'DISMISSED' } }))
  })
  it('preserves safe authorization errors even for an empty legacy 403 body', async () => {
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 403, data: '' })
    await expect(new ReportsApiRepository().list(query)).rejects.toMatchObject({ code: 'FORBIDDEN' })
  })
  it('normalizes route inputs to the actually supported paging and report states', () => {
    expect(readReportsQuery({ page: '2', size: '5', state: 'REVIEWED' })).toEqual({ page: 2, size: 5, state: 'REVIEWED' })
    expect(readReportsQuery({ page: '-1', size: '100', state: 'APPROVED' })).toEqual(query)
  })
})
describe('T24 report loading and account boundaries', () => {
  it('coalesces list/stats loads without confusing filtered totals with global KPIs', async () => {
    const f = fixture(), pending = deferred<ContentPage<ReportRecord>>(), counts = deferred<typeof statistics>()
    vi.mocked(f.repository.list).mockReturnValue(pending.promise); vi.mocked(f.repository.statistics).mockReturnValue(counts.promise)
    const first = f.state.load(), stats = f.state.loadStatistics()
    expect(f.state.load()).toBe(first); expect(f.state.loadStatistics()).toBe(stats)
    pending.resolve(page()); counts.resolve(statistics); await Promise.all([first, stats])
    expect(f.state.total.value).toBe(1); expect(f.state.statistics.value?.total).toBe(127)
    await f.state.loadStatistics(); expect(f.repository.statistics).toHaveBeenCalledTimes(1)
  })
  it('drops a late response from a different page/filter', async () => {
    const f = fixture(), old = deferred<ContentPage<ReportRecord>>()
    vi.mocked(f.repository.list).mockReturnValueOnce(old.promise).mockResolvedValueOnce(page([report(2)]))
    const request = f.state.load()
    await f.state.load({ ...query, state: 'REVIEWED' })
    old.resolve(page()); await request
    expect(f.state.items.value[0].id).toBe(2)
  })
  it('clears all PII/counters when session changes and ignores old statistics', async () => {
    const f = fixture(), old = deferred<typeof statistics>()
    await f.state.load(); vi.mocked(f.repository.statistics).mockReturnValueOnce(old.promise)
    const request = f.state.loadStatistics()
    f.session.value = 'admin-B'; expect(f.state.items.value).toEqual([])
    await f.state.loadStatistics(); old.resolve({ ...statistics, total: 999 }); await request
    expect(f.state.statistics.value?.total).toBe(127)
    f.session.value = null; expect(f.state.statistics.value).toBeNull()
  })
  it('clears private data and KPI on loss of permission; supports a network retry', async () => {
    const f = fixture(); await Promise.all([f.state.load(), f.state.loadStatistics()])
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Denied', 'FORBIDDEN'))
    await f.state.load(query, true)
    expect(f.state.items.value).toEqual([]); expect(f.state.statistics.value).toBeNull(); expect(f.state.needsLogin.value).toBe(true)
    vi.mocked(f.repository.list).mockRejectedValueOnce(new AppError('Network Error', 'NETWORK_ERROR'))
    await f.state.load(query, true); expect(f.state.error.value).toContain('kết nối')
    await f.state.load(query, true); expect(f.state.loaded.value).toBe(true)
  })
  it('keeps the list usable when only KPI loading fails', async () => {
    const f = fixture(); await f.state.load()
    vi.mocked(f.repository.statistics).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    await f.state.loadStatistics()
    expect(f.state.loaded.value).toBe(true); expect(f.state.items.value.length).toBe(1)
    expect(f.state.statistics.value).toBeNull(); expect(f.state.statsError.value).toBeTruthy()
  })
})
describe('T24 unavailable target handling', () => {
  it('reuses T23 detail state but hides deleted content and retains real permission failures', async () => {
    const repository = { detail: vi.fn() }, state = createReportedPost(repository, ref<string | null>('admin'))
    disposers.push(state.dispose)
    repository.detail.mockResolvedValue({ visibility: 'DELETED' } as PostRecord)
    await state.open(3); expect(state.error.value).toBe(unavailableContent); expect(state.post.value).toBeNull()
    repository.detail.mockRejectedValueOnce(new AppError('missing', 'NOT_FOUND'))
    await state.open(4); expect(state.error.value).toBe(unavailableContent)
    repository.detail.mockRejectedValueOnce(new AppError('Denied', 'FORBIDDEN'))
    await state.open(5); expect(state.needsLogin.value).toBe(true); expect(state.error.value).toBe('Denied')
  })
})
