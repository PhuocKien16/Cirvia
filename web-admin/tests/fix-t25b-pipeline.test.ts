import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { ModerationApiRepository, parseAnalysisDetail, parseModerationStatistics, requireModerationSuccess } from '../src/features/moderation/data/moderation-api-repository'
import { createModerationState } from '../src/features/moderation/application/moderation-state'
import { initialModerationQuery, type AnalysisDetail, type AnalysisPage, type ModerationRepository, type ModerationStatistics, type ModerationStatus } from '../src/features/moderation/domain/moderation'
vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const status = (): ModerationStatus => ({ enabled: true, keyConfigured: true, model: 'omni-moderation-latest', storageState: 'READY', observeOnly: true, rankingEnabled: false, ruleVersion: 'flags-v1:no-score', pendingInProcess: 0 })
const detail = (id = 1): AnalysisDetail => ({ analysis: { id, jobId: id, targetType: 'POST', targetId: 10, postId: 10, authorId: 2, authorName: 'Test fixture', excerpt: 'Text', publicationStatus: 'PUBLISHED', contentAvailable: true, sourceCurrent: true, sourceState: 'CURRENT', analysisStatus: 'COMPLETED', providerFlagged: false, recommendedAction: 'ALLOW', priorityLevel: 'LOW', riskPriorityScore: null, highestCategoryScore: .01, detectedCategories: [], model: 'test-model', ruleVersion: 'flags-v1:no-score', evaluatedAt: '2026-11-18T00:00:00Z', validUntil: null, errorCode: null, jobStatus: 'COMPLETED' }, contentText: 'Text', contentFingerprint: 'a'.repeat(64), configuredModel: 'omni-moderation-latest', redactionVersion: 'v1', providerRequestId: 'modr-test', providerAttempts: 1, categoryFlags: { hate: false, illicit: null }, categoryScores: { hate: .01, illicit: 0 }, categoryAppliedInputTypes: { hate: ['text'], illicit: [] }, reasonCodes: ['NO_PROVIDER_FLAG_ADVISORY_ONLY'] })
const page = (): AnalysisPage => ({ content: [detail().analysis], totalElements: 100, totalPages: 10, number: 0, size: 10 })
const stats = (): ModerationStatistics => ({ totalRecords: 100, completed: 98, needsReview: 12, highPriority: 3, failed: 1, unavailable: 1, view: 'current', asOf: '2026-11-18T00:00:00Z' })
function deferred<T>() { let resolve!: (value: T) => void; const promise = new Promise<T>(yes => { resolve = yes }); return { promise, resolve } }
const disposers: (() => void)[] = []
function fixture() {
  const repository: ModerationRepository = { status: vi.fn(async () => status()), list: vi.fn(async () => page()), statistics: vi.fn(async () => stats()), detail: vi.fn(async id => detail(id)) }
  const session = ref<string | null>('admin-A'), state = createModerationState(repository, session)
  disposers.push(state.dispose); return { repository, session, state }
}
beforeEach(() => vi.clearAllMocks())
afterEach(() => disposers.splice(0).forEach(stop => stop()))

describe('FIX-T25B API mapping', () => {
  it('passes search, category, server paging and history scope to real read endpoints', async () => {
    const api = new ModerationApiRepository(), query = { ...initialModerationQuery(), page: 1, size: 1, category: 'hate', q: '10', view: 'history' as const }
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { content: [detail().analysis], number: 1, size: 1, totalElements: 10, totalPages: 10 } })
    expect((await api.list(query)).totalElements).toBe(10)
    expect(httpClient.get).toHaveBeenCalledWith('/admin/moderation/analyses', expect.objectContaining({ params: query }))
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: stats() }); expect((await api.statistics(query)).completed).toBe(98)
    expect(httpClient.get).toHaveBeenLastCalledWith('/admin/moderation/statistics', expect.objectContaining({ params: query }))
  })
  it('preserves nullable flags and unconfigured scores without treating them as safe', () => {
    const value = parseAnalysisDetail(detail()); expect(value.categoryFlags.illicit).toBeNull(); expect(value.analysis.riskPriorityScore).toBeNull()
    const failed = detail(); Object.assign(failed.analysis, { analysisStatus: 'FAILED', providerFlagged: null, recommendedAction: null, priorityLevel: null, riskPriorityScore: null, highestCategoryScore: null, errorCode: 'TIMEOUT' })
    expect(parseAnalysisDetail(failed).analysis.priorityLevel).toBeNull()
    failed.analysis.priorityLevel = 'LOW'; expect(() => parseAnalysisDetail(failed)).toThrow()
  })
  it('rejects inconsistent counts and source text attached to a stale fingerprint', () => {
    expect(() => parseModerationStatistics({ ...stats(), completed: 100 })).toThrow()
    const stale = detail(); stale.analysis.sourceCurrent = false; stale.analysis.sourceState = 'EDITED'; stale.analysis.excerpt = null
    expect(() => parseAnalysisDetail(stale)).toThrow(); stale.contentText = null; expect(parseAnalysisDetail(stale).contentText).toBeNull()
  })
  it('distinguishes missing API, missing schema, service failure and expired authorization', () => {
    for (const [statusCode, data, code] of [[404, {}, 'API_MISSING'], [503, { code: 'SCHEMA_MISSING' }, 'SCHEMA_MISSING'], [500, {}, 'MODERATION_REQUEST_FAILED'], [403, {}, 'FORBIDDEN']] as const) {
      try { requireModerationSuccess({ status: statusCode, data }); throw new Error('Expected rejection') } catch (e) { expect(e).toBeInstanceOf(AppError); expect((e as AppError).code).toBe(code) }
    }
    expect(() => requireModerationSuccess({ status: 404, data: {} }, true)).toThrow('Không tìm thấy bản phân tích này')
  })
})
describe('FIX-T25B read lifecycle', () => {
  it('uses server aggregates for the whole result, independently from the loaded page', async () => {
    const f = fixture(); await f.state.load()
    expect(f.state.page.value?.content).toHaveLength(1); expect(f.state.statistics.value?.completed).toBe(98)
    expect(f.state.statistics.value?.highPriority).toBe(3); expect(f.state.error.value).toBeNull()
  })
  it('renders genuine empty results as success, including an unconfigured AI provider', async () => {
    const f = fixture(); vi.mocked(f.repository.status).mockResolvedValue({ ...status(), enabled: false, keyConfigured: false })
    vi.mocked(f.repository.list).mockResolvedValue({ ...page(), content: [], totalElements: 0, totalPages: 0 })
    vi.mocked(f.repository.statistics).mockResolvedValue({ ...stats(), totalRecords: 0, completed: 0, needsReview: 0, highPriority: 0, failed: 0, unavailable: 0 })
    await f.state.load(); expect(f.state.page.value?.totalElements).toBe(0); expect(f.state.error.value).toBeNull(); expect(f.state.status.value?.keyConfigured).toBe(false)
  })
  it('reports schema readiness without issuing queries against missing tables', async () => {
    const f = fixture(); vi.mocked(f.repository.status).mockResolvedValue({ ...status(), storageState: 'SCHEMA_MISSING' })
    await f.state.load(); expect(f.repository.list).not.toHaveBeenCalled(); expect(f.state.errorCode.value).toBe('SCHEMA_MISSING'); expect(f.state.statistics.value).toBeNull()
  })
  it('does not replace a load failure with fabricated empty history or zero KPIs', async () => {
    const f = fixture(); await f.state.load(); vi.mocked(f.repository.list).mockRejectedValue(new AppError('API chưa có', 'API_MISSING'))
    await f.state.load(); expect(f.state.page.value).toBeNull(); expect(f.state.statistics.value).toBeNull(); expect(f.state.errorCode.value).toBe('API_MISSING')
  })
  it('ignores responses from an older filter and clears everything when the admin session changes', async () => {
    const f = fixture(), pending = deferred<AnalysisPage>()
    vi.mocked(f.repository.list).mockReturnValueOnce(pending.promise)
    const old = f.state.load(); await vi.waitFor(() => expect(f.repository.list).toHaveBeenCalledOnce())
    await f.state.load({ ...initialModerationQuery(), targetType: 'COMMENT' }); pending.resolve({ ...page(), content: [] }); await old
    expect(f.state.params.value.targetType).toBe('COMMENT'); expect(f.state.page.value?.content).toHaveLength(1)
    await f.state.open(1); f.session.value = 'admin-B'; expect(f.state.page.value).toBeNull(); expect(f.state.detail.value).toBeNull(); expect(f.state.status.value).toBeNull()
  })
  it('drops detail responses after closing or logout and handles expired sessions safely', async () => {
    const f = fixture(), pending = deferred<AnalysisDetail>(); vi.mocked(f.repository.detail).mockReturnValueOnce(pending.promise)
    const request = f.state.open(1); f.state.close(); pending.resolve(detail()); await request; expect(f.state.detail.value).toBeNull()
    await f.state.load(); vi.mocked(f.repository.detail).mockRejectedValue(new AppError('Đăng nhập lại', 'FORBIDDEN'))
    await f.state.open(2); expect(f.state.needsLogin.value).toBe(true); expect(f.state.page.value).toBeNull(); expect(f.state.detail.value).toBeNull()
    f.session.value = null; await f.state.load(); expect(f.state.status.value).toBeNull()
  })
})
