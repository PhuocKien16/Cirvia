import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { createReportReviewState } from '../src/features/reports/application/report-review-state'
import { createReportsState } from '../src/features/reports/application/reports-state'
import { parseReportDetail, ReportsApiRepository } from '../src/features/reports/data/reports-api-repository'
import { reportTransitions, type ReportDetail, type ReportRecord, type ReportReviewRepository, type ReportState, type ReportsRepository } from '../src/features/reports/domain/report'

vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn(), patch: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const report = (state: ReportState = 'PENDING', id = 1): ReportRecord => ({ id, reporterId: 5, reporterDisplayName: 'Người gửi', targetType: 'POST', targetId: 7,
  targetSnippet: 'Nội dung', targetAuthorId: 8, targetAuthorDisplayName: 'Tác giả', reason: 'SPAM', detail: null, state,
  reviewedById: state === 'PENDING' ? null : 9, reviewedAt: state === 'PENDING' ? null : '2026-11-18T00:00:00Z', resolutionNote: null, createdAt: null })
const detail = (state: ReportState = 'PENDING', id = 1): ReportDetail => ({ report: report(state, id), targetPostId: 7, targetText: 'Nội dung đầy đủ', targetVisibility: 'PUBLISHED' })
function deferred<T>() {
  let resolve!: (value: T) => void, reject!: (reason: unknown) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}
const disposers: (() => void)[] = []
function fixture() {
  const repository: ReportReviewRepository = { detail: vi.fn(async id => detail('PENDING', id)), supportsReview: vi.fn(async () => true), review: vi.fn(async (id, request) => detail(request.state, id)) }
  const session = ref<string | null>('admin-A'), effects = { refresh: vi.fn(async () => {}), deny: vi.fn(), busy: vi.fn(() => false) }
  const state = createReportReviewState(repository, session, effects); disposers.push(state.dispose)
  return { repository, session, effects, state }
}
beforeEach(() => { vi.clearAllMocks(); vi.stubGlobal('window', { location: { origin: 'https://admin.test' } }) })
afterEach(() => { disposers.splice(0).forEach(stop => stop()); vi.unstubAllGlobals() })

describe('T24 review lifecycle and request isolation', () => {
  it('exposes only approved transitions and does not submit terminal/unsupported actions', async () => {
    expect(reportTransitions('PENDING')).toEqual(['REVIEWED', 'DISMISSED'])
    expect(reportTransitions('REVIEWED')).toEqual(['RESOLVED', 'DISMISSED'])
    expect(reportTransitions('RESOLVED')).toEqual([]); expect(reportTransitions('DISMISSED')).toEqual([])
    const f = fixture(); await f.state.open(1)
    expect(await f.state.review('RESOLVED', '')).toBe(false)
    f.state.canReview.value = false
    expect(await f.state.review('REVIEWED', '')).toBe(false)
    expect(f.repository.review).not.toHaveBeenCalled()
  })
  it('deduplicates detail loads and ignores an old report response', async () => {
    const f = fixture(), old = deferred<ReportDetail>()
    vi.mocked(f.repository.detail).mockReturnValueOnce(old.promise).mockResolvedValueOnce(detail('REVIEWED', 2))
    const first = f.state.open(1); expect(f.state.open(1)).toBe(first)
    await f.state.open(2); old.resolve(detail()); await first
    expect(f.state.detail.value?.report.id).toBe(2)
    f.state.close(); expect(f.state.detail.value).toBeNull()
  })
  it('submits once with expectedState and applies actor/time only from confirmed response', async () => {
    const f = fixture(), pending = deferred<ReportDetail>(); await f.state.open(1)
    vi.mocked(f.repository.review).mockReturnValue(pending.promise)
    const mutation = f.state.review('REVIEWED', 'Ghi chú')
    expect(await f.state.review('REVIEWED', 'Ghi chú')).toBe(false)
    f.state.close(); expect(f.state.id.value).toBe(1)
    expect(f.state.detail.value?.report.state).toBe('PENDING')
    expect(f.repository.review).toHaveBeenCalledWith(1, { expectedState: 'PENDING', state: 'REVIEWED', resolutionNote: 'Ghi chú' })
    pending.resolve(detail('REVIEWED')); expect(await mutation).toBe(true)
    expect(f.state.detail.value?.report.reviewedById).toBe(9)
    expect(f.effects.refresh).toHaveBeenCalledTimes(1)
  })
  it('refetches stale report and counts on 409 without claiming success', async () => {
    const f = fixture(); await f.state.open(1)
    vi.mocked(f.repository.review).mockRejectedValue(new AppError('Đã thay đổi', 'REPORT_CONFLICT'))
    vi.mocked(f.repository.detail).mockResolvedValue(detail('DISMISSED'))
    expect(await f.state.review('REVIEWED', 'Không được ghi đè')).toBe(false)
    expect(f.state.detail.value?.report.state).toBe('DISMISSED')
    expect(f.state.conflicted.value).toBe(true); expect(f.state.needsRefresh.value).toBe(false)
    expect(f.state.mutationError.value).toBe('Đã thay đổi'); expect(f.effects.refresh).toHaveBeenCalledTimes(1)
  })
  it('preserves detail after network failure, blocks uncertain retry and supports fresh reload', async () => {
    const f = fixture(); await f.state.open(1)
    vi.mocked(f.repository.review).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    expect(await f.state.review('REVIEWED', 'Bản nháp')).toBe(false)
    expect(f.state.detail.value?.report.state).toBe('PENDING'); expect(f.state.mutationError.value).toContain('làm mới')
    expect(f.state.needsRefresh.value).toBe(true)
    expect(await f.state.review('REVIEWED', 'Bản nháp')).toBe(false)
    expect(f.repository.review).toHaveBeenCalledTimes(1)
    await f.state.open(1); expect(f.state.needsRefresh.value).toBe(false)
  })
  it('keeps old context and requires refresh when the 409 refetch itself fails', async () => {
    const f = fixture(); await f.state.open(1)
    vi.mocked(f.repository.review).mockRejectedValue(new AppError('Đã thay đổi', 'REPORT_CONFLICT'))
    vi.mocked(f.repository.detail).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    expect(await f.state.review('REVIEWED', 'Bản nháp')).toBe(false)
    expect(f.state.detail.value?.report.state).toBe('PENDING')
    expect(f.state.needsRefresh.value).toBe(true)
    expect(f.effects.refresh).not.toHaveBeenCalled()
    expect(await f.state.review('REVIEWED', 'Bản nháp')).toBe(false)
    expect(f.repository.review).toHaveBeenCalledTimes(1)
  })
  it('clears report and parent state on permission loss, never success', async () => {
    const f = fixture(); await f.state.open(1)
    vi.mocked(f.repository.review).mockRejectedValue(new AppError('Denied', 'FORBIDDEN'))
    expect(await f.state.review('REVIEWED', '')).toBe(false)
    expect(f.state.detail.value).toBeNull(); expect(f.state.needsLogin.value).toBe(true)
    expect(f.effects.deny).toHaveBeenCalledWith('Denied')
  })
  it('drops an old-account mutation without refreshing or leaking report data to the next account', async () => {
    const f = fixture(), pending = deferred<ReportDetail>(); await f.state.open(1)
    vi.mocked(f.repository.review).mockReturnValue(pending.promise)
    const mutation = f.state.review('REVIEWED', 'A note')
    f.session.value = 'admin-B'; await f.state.open(2)
    pending.resolve(detail('REVIEWED')); expect(await mutation).toBe(false)
    expect(f.state.detail.value?.report.id).toBe(2); expect(f.effects.refresh).not.toHaveBeenCalled()
  })
  it('does not submit during list refresh or with an oversized note', async () => {
    const f = fixture(); await f.state.open(1)
    f.effects.busy.mockReturnValueOnce(true)
    expect(await f.state.review('REVIEWED', '')).toBe(false)
    expect(await f.state.review('REVIEWED', 'a'.repeat(1001))).toBe(false)
    expect(f.repository.review).not.toHaveBeenCalled()
  })
})
describe('T24 authoritative API contracts', () => {
  it('projects real wrapper context and rejects a mismatched report association', () => {
    expect(parseReportDetail(detail(), 1)).toEqual(detail())
    expect(() => parseReportDetail(detail(), 2)).toThrow(AppError)
    expect(() => parseReportDetail({ ...detail(), targetPostId: 99 }, 1)).toThrow(AppError)
    expect(parseReportDetail({ ...detail(), targetText: null, targetVisibility: 'DELETED' }, 1).targetText).toBeNull()
  })
  it('uses exact PATCH contract and translates 409, while rejecting fake 200 success', async () => {
    const repo = new ReportsApiRepository(), request = { expectedState: 'PENDING' as const, state: 'REVIEWED' as const, resolutionNote: 'note' }
    vi.mocked(httpClient.patch).mockResolvedValueOnce({ status: 200, data: detail('REVIEWED') })
    expect((await repo.review(1, request)).report.state).toBe('REVIEWED')
    expect(httpClient.patch).toHaveBeenCalledWith('/admin/reports/1/review', request, expect.any(Object))
    vi.mocked(httpClient.patch).mockResolvedValueOnce({ status: 409, data: { message: 'Conflict' } })
    await expect(repo.review(1, request)).rejects.toMatchObject({ code: 'REPORT_CONFLICT' })
    vi.mocked(httpClient.patch).mockResolvedValueOnce({ status: 200, data: detail('PENDING') })
    await expect(repo.review(1, request)).rejects.toMatchObject({ code: 'INVALID_RESPONSE' })
  })
  it('only enables review when the running OpenAPI declares PATCH', async () => {
    const repo = new ReportsApiRepository()
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: {} } })
    expect(await repo.supportsReview()).toBe(false)
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { paths: { '/api/v1/admin/reports/{id}/review': { patch: {} } } } })
    expect(await repo.supportsReview()).toBe(true)
  })
  it('forces fresh list/count requests after review, so pre-review responses cannot overwrite them', async () => {
    const old = deferred<any>(), oldCounts = deferred<any>(), session = ref<string | null>('A')
    const query = { page: 0, size: 10, state: null }
    const stats = { total: 1, PENDING: 0, REVIEWED: 1, RESOLVED: 0, DISMISSED: 0 }
    const repository: ReportsRepository = {
      list: vi.fn().mockReturnValueOnce(old.promise).mockResolvedValueOnce({ content: [report('REVIEWED')], totalElements: 1, totalPages: 1, number: 0, size: 10 }),
      statistics: vi.fn().mockReturnValueOnce(oldCounts.promise).mockResolvedValueOnce(stats)
    }
    const state = createReportsState(repository, session); disposers.push(state.dispose)
    const first = state.load(query), counts = state.loadStatistics()
    await Promise.all([state.load(query, true), state.loadStatistics(true)])
    old.resolve({ content: [report()], totalElements: 1, totalPages: 1, number: 0, size: 10 }); oldCounts.resolve({ ...stats, PENDING: 1, REVIEWED: 0 })
    await Promise.all([first, counts])
    expect(state.items.value[0].state).toBe('REVIEWED'); expect(state.statistics.value?.PENDING).toBe(0)
  })
})
