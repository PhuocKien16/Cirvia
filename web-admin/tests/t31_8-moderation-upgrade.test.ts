import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { ModerationApiRepository, moderationParams, parseJobPage, parseTestLab } from '../src/features/moderation/data/moderation-api-repository'
import { createModerationLabState } from '../src/features/moderation/application/moderation-lab-state'
import { createModerationRetryState } from '../src/features/moderation/application/moderation-retry-state'
import { createModerationState } from '../src/features/moderation/application/moderation-state'
import { initialJobQuery, initialModerationQuery, type ModerationLabRepository, type ModerationRepository, type TestLabResponse, type ModerationJob, type ModerationAudit, type ModerationRetryRepository } from '../src/features/moderation/domain/moderation'
vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn(), post: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const id = 'e65e25a9-2e6a-4d0c-afd3-c9b9b03c9df2'
const result = (requestId = id): TestLabResponse => ({ clientRequestId: requestId, provider: { analysisStatus: 'COMPLETED', providerFlagged: false, categoryFlags: { hate: false, illicit: null }, categoryScores: { hate: .0001, illicit: .001 }, categoryAppliedInputTypes: { hate: ['text'], illicit: ['text'] }, model: 'synthetic-provider-fixture', providerRequestId: 'modr-fixture', errorCode: null, attempts: 1 }, decision: { recommendedAction: 'REVIEW', priorityLevel: 'MEDIUM', riskPriorityScore: null, ruleVersion: 'test-rule:no-score', reasonCodes: ['CATEGORY_UNAVAILABLE:illicit'] }, evaluatedAt: '2026-11-20T00:00:00Z', configuredModel: 'omni-moderation-latest', redactionVersion: 'text-minimization-v1', sandbox: true, persisted: false })
const queue = () => ({ content: [{ id: 1, targetType: 'POST', targetId: 2, jobStatus: 'FAILED', attemptCount: 2, configuredModel: 'omni-moderation-latest', createdAt: '2026-11-20T00:00:00Z', updatedAt: '2026-11-20T00:00:00Z', nextAttemptAt: null, lockedUntil: null, latestAnalysisId: null, latestAnalysisAttempt: null, errorCode: 'WORKER_OUTCOME_UNKNOWN' }], totalElements: 1, totalPages: 1, number: 0, size: 5, counts: { queued: 3, processing: 1, failed: 1, completed: 5, superseded: 2 }, asOf: '2026-11-20T00:00:00Z' })
const disposers: (() => void)[] = []
beforeEach(() => vi.clearAllMocks())
afterEach(() => disposers.splice(0).forEach(fn => fn()))

describe('T31.8 real queue and model/date contract', () => {
  it('keeps real global queue counts distinct from the loaded page and unknown outcomes explicit', async () => {
    const parsed = parseJobPage(queue(), initialJobQuery())
    expect(parsed.counts.queued).toBe(3); expect(parsed.totalElements).toBe(1); expect(parsed.content[0]?.latestAnalysisId).toBeNull()
    vi.mocked(httpClient.get).mockResolvedValue({ status: 200, data: queue() })
    await new ModerationApiRepository().queue(initialJobQuery())
    expect(httpClient.get).toHaveBeenCalledWith('/admin/moderation/jobs', expect.objectContaining({ params: initialJobQuery() }))
  })
  it('rejects invalid queue counts/status and never synthesizes an analysis ID', () => {
    const negative = queue(); negative.counts.failed = -1
    expect(() => parseJobPage(negative, initialJobQuery())).toThrow()
    const wrong = queue(); wrong.content[0]!.jobStatus = 'SAFE'
    expect(() => parseJobPage(wrong, initialJobQuery())).toThrow()
  })
  it('sends exact model and UTC dates and rejects reversed ranges before any HTTP', () => {
    const query = { ...initialModerationQuery(), model: 'omni-moderation-latest', from: '2026-11-20T10:00:00+07:00', to: '2026-11-20T11:00:00+07:00' }
    expect(moderationParams(query)).toMatchObject({ model: query.model, from: '2026-11-20T03:00:00.000Z', to: '2026-11-20T04:00:00.000Z' })
    expect(() => moderationParams({ ...query, to: query.from })).toThrow()
    expect(() => moderationParams({ ...query, from: 'bad-date' })).toThrow()
    expect(query.from).toBe('2026-11-20T10:00:00+07:00')
  })
  it('queue access denial clears protected cached history and counters', async () => {
    const repository: ModerationRepository = {
      status: vi.fn(async () => ({ enabled: true, keyConfigured: true, model: 'test', storageState: 'READY', observeOnly: true, rankingEnabled: false, ruleVersion: 'test', pendingInProcess: 0 })),
      list: vi.fn(async () => ({ content: [], totalElements: 0, totalPages: 0, number: 0, size: 10 })),
      statistics: vi.fn(async () => ({ totalRecords: 0, completed: 0, needsReview: 0, highPriority: 0, failed: 0, unavailable: 0, view: 'current', asOf: '2026-11-20T00:00:00Z' })),
      detail: vi.fn(), queue: vi.fn(async () => { throw new AppError('Cần đăng nhập lại', 'UNAUTHORIZED') })
    }
    const state = createModerationState(repository, ref<string | null>('admin-test')); disposers.push(state.dispose)
    await state.load(); expect(state.page.value).toBeNull(); expect(state.queue.value).toBeNull(); expect(state.needsLogin.value).toBe(true)
  })
})

describe('T31.8 Test Lab honest response contract', () => {
  it('preserves provider signals and unknown flags without inventing a score', () => {
    const parsed = parseTestLab(result()); expect(parsed.provider.categoryScores.hate).toBe(.0001); expect(parsed.provider.categoryFlags.illicit).toBeNull()
    expect(parsed.decision.riskPriorityScore).toBeNull(); expect(parsed.persisted).toBe(false)
  })
  it('rejects a production-history response, mismatched categories and a safe conclusion on failure', () => {
    expect(() => parseTestLab({ ...result(), persisted: true })).toThrow()
    const mismatch = result(); delete mismatch.provider.categoryScores.hate; expect(() => parseTestLab(mismatch)).toThrow()
    const failed = result(); failed.provider.analysisStatus = 'UNAVAILABLE'; failed.provider.errorCode = 'TIMEOUT'
    expect(() => parseTestLab(failed)).toThrow()
  })
  it('maps rate, conflict, authentication and unsupported API failures without fabricated output', async () => {
    const api = new ModerationApiRepository(), request = { clientRequestId: id, text: 'Mẫu tổng hợp.', synthetic: true as const }
    for (const [status, code] of [[429, 'TEST_LAB_RATE_LIMITED'], [409, 'TEST_LAB_CONFLICT'], [403, 'FORBIDDEN'], [401, 'UNAUTHORIZED'], [404, 'API_MISSING']] as const) {
      vi.mocked(httpClient.post).mockResolvedValueOnce({ status, data: {} })
      await expect(api.testLab(request)).rejects.toMatchObject({ code })
    }
    vi.mocked(httpClient.post).mockResolvedValueOnce({ status: 200, data: result('00000000-0000-0000-0000-000000000000') })
    await expect(api.testLab(request)).rejects.toThrow()
  })
})

describe('T31.8 Test Lab request and session lifecycle', () => {
  function setup(repository: ModerationLabRepository) { const session = ref<string | null>('admin-A'), state = createModerationLabState(repository, session); disposers.push(state.dispose); return { session, state } }
  it('requires synthetic consent and enforces UTF-16 limit before invoking repository', async () => {
    const repository = { testLab: vi.fn() }, { state } = setup(repository)
    state.text.value = 'Mẫu thử'; await state.analyze(); expect(repository.testLab).not.toHaveBeenCalled()
    state.synthetic.value = true; state.text.value = '😀'.repeat(1501); await state.analyze(); expect(repository.testLab).not.toHaveBeenCalled()
  })
  it('reuses UUID after a network error and rotates it only when the text changes', async () => {
    const repository = { testLab: vi.fn().mockRejectedValueOnce(new Error('network')).mockImplementation(async request => result(request.clientRequestId)) }, { state } = setup(repository)
    state.text.value = 'Mẫu tổng hợp một'; state.synthetic.value = true
    await state.analyze(); const first = repository.testLab.mock.calls[0]![0].clientRequestId
    await state.analyze(); expect(repository.testLab.mock.calls[1]![0].clientRequestId).toBe(first); expect(state.response.value?.sandbox).toBe(true)
    state.text.value = 'Mẫu tổng hợp hai'; expect(state.response.value).toBeNull()
    await state.analyze(); expect(repository.testLab.mock.calls[2]![0].clientRequestId).not.toBe(first)
  })
  it('drops an in-flight result and clears entered text on session change', async () => {
    let resolve!: (value: TestLabResponse) => void
    const pending = new Promise<TestLabResponse>(yes => { resolve = yes }), repository = { testLab: vi.fn(() => pending) }, { state, session } = setup(repository)
    state.text.value = 'Mẫu phiên A'; state.synthetic.value = true; const request = state.analyze(); session.value = 'admin-B'; resolve(result()); await request
    expect(state.text.value).toBe(''); expect(state.response.value).toBeNull(); expect(state.loading.value).toBe(false)
  })
  it('clears entered text and requires login on access denial', async () => {
    const repository = { testLab: vi.fn(async () => { throw new AppError('Phiên hết hạn', 'UNAUTHORIZED') }) }, { state } = setup(repository)
    state.text.value = 'Mẫu tổng hợp'; state.synthetic.value = true; await state.analyze()
    expect(state.text.value).toBe(''); expect(state.response.value).toBeNull(); expect(state.needsLogin.value).toBe(true)
  })
})

describe('T31.8 explicit audited reanalysis', () => {
  const audit = (requestId = id): ModerationAudit => ({ id: 12, requestedById: 3, clientRequestId: requestId, jobId: 1, sourceAnalysisId: null, sourceFingerprint: 'a'.repeat(64), actionType: 'REANALYZE', reasonCode: 'RETRY_FAILURE', attemptBaseline: 2, requestedAt: '2026-11-20T00:00:00Z' })
  const job = (): ModerationJob => queue().content[0] as ModerationJob
  function setup(repository: ModerationRetryRepository) { const session = ref<string | null>('admin-A'), denied = vi.fn(), state = createModerationRetryState(repository, session, denied); disposers.push(state.dispose); return { session, denied, state } }
  function repository(): ModerationRetryRepository { return { audit: vi.fn(async () => ({ content: [], totalElements: 0, totalPages: 0, number: 0, size: 5 })), retry: vi.fn(async (_job, request) => ({ audit: audit(request.clientRequestId), jobStatus: 'QUEUED', alreadyRequested: false })) } }
  it('requires explicit confirmation and preserves UUID and expected attempt after a lost acknowledgment', async () => {
    const repo = repository(), { state } = setup(repo)
    vi.mocked(repo.retry).mockRejectedValueOnce(new AppError('Chưa xác nhận', 'REANALYSIS_UNAVAILABLE'))
    await state.open(job()); await state.submit(); expect(repo.retry).not.toHaveBeenCalled()
    state.confirmed.value = true; await state.submit(); const first = vi.mocked(repo.retry).mock.calls[0]![1]
    await state.submit(); expect(vi.mocked(repo.retry).mock.calls[1]![1]).toEqual(first); expect(first.expectedAttemptCount).toBe(2)
    expect(state.receipt.value?.audit.id).toBe(12); await state.submit(); expect(repo.retry).toHaveBeenCalledTimes(2)
  })
  it('drops the receipt on logout and notifies the center when authorization is denied', async () => {
    const repo = repository(), { state, session, denied } = setup(repo)
    await state.open(job()); session.value = null; expect(state.job.value).toBeNull(); expect(state.audit.value).toBeNull()
    session.value = 'admin-A'; await state.open(job()); state.confirmed.value = true
    vi.mocked(repo.retry).mockRejectedValueOnce(new AppError('Cần đăng nhập', 'FORBIDDEN')); await state.submit()
    expect(state.job.value).toBeNull(); expect(state.receipt.value).toBeNull(); expect(denied).toHaveBeenCalledOnce()
  })
  it('accepts only the receipt for this exact job, UUID, reason and attempt', async () => {
    const api = new ModerationApiRepository(), request = { clientRequestId: id, expectedAttemptCount: 2, reasonCode: 'RETRY_FAILURE' as const }
    vi.mocked(httpClient.post).mockResolvedValueOnce({ status: 202, data: { audit: audit(), jobStatus: 'QUEUED', alreadyRequested: false } })
    expect((await api.retry(1, request)).audit.attemptBaseline).toBe(2)
    vi.mocked(httpClient.post).mockResolvedValueOnce({ status: 202, data: { audit: { ...audit(), jobId: 99 }, jobStatus: 'QUEUED', alreadyRequested: false } })
    await expect(api.retry(1, request)).rejects.toThrow()
    for (const [status, code] of [[409, 'REANALYSIS_CONFLICT'], [429, 'REANALYSIS_RATE_LIMITED'], [503, 'REANALYSIS_UNAVAILABLE'], [403, 'FORBIDDEN']] as const) {
      vi.mocked(httpClient.post).mockResolvedValueOnce({ status, data: {} }); await expect(api.retry(1, request)).rejects.toMatchObject({ code })
    }
  })
  it('rejects an audit row pointing at a different job', async () => {
    vi.mocked(httpClient.get).mockResolvedValueOnce({ status: 200, data: { content: [audit()], totalElements: 1, totalPages: 1, number: 0, size: 5 } })
    await expect(new ModerationApiRepository().audit(99, 0, 5)).rejects.toThrow()
  })
})
