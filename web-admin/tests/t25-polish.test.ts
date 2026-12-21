import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { httpClient } from '../src/core/http/client'
import { ModerationApiRepository, parseAnalysisDetail, requireModerationSuccess } from '../src/features/moderation/data/moderation-api-repository'
import { createModerationState } from '../src/features/moderation/application/moderation-state'
import { categories, categoryLabel, reasonLabel, sourceLabel, sourceMessage } from '../src/features/moderation/presentation/moderation-format'
import { initialModerationQuery, sourceStates, type AnalysisDetail, type ModerationRepository, type SourceState } from '../src/features/moderation/domain/moderation'
vi.mock('../src/core/http/client', () => ({ httpClient: { get: vi.fn() } }))
vi.mock('../src/core/config/env', () => ({ env: { dataMode: 'api', apiBaseUrl: 'https://api.test/api/v1' } }))
const fixture = (): AnalysisDetail => ({ analysis: { id: 1, jobId: 1, targetType: 'POST', targetId: 10, postId: 10, authorId: 2, authorName: 'Test fixture', excerpt: 'Text', publicationStatus: 'PUBLISHED', contentAvailable: true, sourceCurrent: true, sourceState: 'CURRENT', analysisStatus: 'COMPLETED', providerFlagged: false, recommendedAction: 'REVIEW', priorityLevel: 'MEDIUM', riskPriorityScore: null, highestCategoryScore: .123456789012345, detectedCategories: [], model: 'test-model', ruleVersion: 'flags-v1:no-score', evaluatedAt: '2026-11-18T00:00:00Z', validUntil: null, errorCode: null, jobStatus: 'COMPLETED' }, contentText: 'Text', contentFingerprint: 'a'.repeat(64), configuredModel: 'omni-moderation-latest', redactionVersion: 'v1', providerRequestId: 'modr-test', providerAttempts: 1, categoryFlags: { 'harassment/threatening': false, illicit: null }, categoryScores: { 'harassment/threatening': .123456789012345, illicit: .0000000123456789 }, categoryAppliedInputTypes: { 'harassment/threatening': ['text'], illicit: [] }, reasonCodes: ['CATEGORY_UNAVAILABLE:illicit'] })
const disposers: (() => void)[] = []
beforeEach(() => vi.clearAllMocks())
afterEach(() => disposers.splice(0).forEach(stop => stop()))

describe('T25-POLISH localized presentation and real contract', () => {
  it('uses a Vietnamese label while sending the exact category code to the server', async () => {
    const option = categories.find(x => x.value === 'harassment/threatening')!
    expect(option.label).toBe('Quấy rối, đe dọa')
    const query = { ...initialModerationQuery(), category: option.value }
    vi.mocked(httpClient.get).mockResolvedValue({ status: 200, data: { content: [], number: 0, size: 10, totalElements: 0, totalPages: 0 } })
    await new ModerationApiRepository().list(query)
    expect(httpClient.get).toHaveBeenCalledWith('/admin/moderation/analyses', expect.objectContaining({ params: expect.objectContaining({ category: 'harassment/threatening' }) }))
    expect(categoryLabel('future/new-category')).toBe('future/new-category')
  })
  it('preserves raw category numbers, nullable flags and technical codes without inventing a Cirvia score', () => {
    const original = fixture(), before = JSON.stringify(original)
    const parsed = parseAnalysisDetail(original)
    expect(parsed.categoryScores).toEqual(original.categoryScores)
    expect(parsed.categoryScores['harassment/threatening']).toBe(.123456789012345)
    expect(parsed.categoryFlags.illicit).toBeNull(); expect(parsed.analysis.riskPriorityScore).toBeNull()
    expect(reasonLabel('CATEGORY_UNAVAILABLE:illicit')).toContain('Hướng dẫn hành vi trái pháp luật')
    expect(JSON.stringify(original)).toBe(before)
  })
  it.each(sourceStates)('shows a precise %s source state and keeps unavailable text hidden', (state: SourceState) => {
    const raw = fixture(), available = ['CURRENT', 'EDITED', 'ANALYSIS_SUPERSEDED'].includes(state)
    Object.assign(raw.analysis, { sourceState: state, sourceCurrent: state === 'CURRENT', contentAvailable: available, excerpt: state === 'CURRENT' ? 'Text' : null })
    if (state === 'PARENT_DELETED') raw.analysis.targetType = 'COMMENT'
    if (state === 'DELETED') raw.analysis.publicationStatus = 'DELETED'
    raw.contentText = state === 'CURRENT' ? 'Text' : null
    const parsed = parseAnalysisDetail(raw)
    expect(parsed.analysis.sourceState).toBe(state); expect(sourceLabel(state)).toBeTruthy(); expect(sourceMessage(state)).toBeTruthy()
    if (state !== 'CURRENT') expect(parsed.contentText).toBeNull()
    if (state === 'UNAVAILABLE') expect(sourceMessage(state)).toContain('Chưa có bằng chứng')
  })
  it('rejects contradictory state/text metadata instead of mislabelling it as an edit or deletion', () => {
    const bad = fixture(); bad.analysis.sourceState = 'DELETED'
    expect(() => parseAnalysisDetail(bad)).toThrow()
    const hidden = fixture(); hidden.analysis.publicationStatus = 'HIDDEN'
    expect(parseAnalysisDetail(hidden).analysis.sourceState).toBe('CURRENT')
  })
  it('distinguishes expired authentication, access restriction and absent analysis', () => {
    for (const [status, expected] of [[401, 'UNAUTHORIZED'], [403, 'FORBIDDEN'], [404, 'NOT_FOUND']] as const) {
      try { requireModerationSuccess({ status, data: {} }, true); throw new Error('Expected denial') }
      catch (failure) { expect(failure).toBeInstanceOf(AppError); expect((failure as AppError).code).toBe(expected) }
    }
    expect(() => requireModerationSuccess({ status: 403, data: {} })).toThrow('Quyền truy cập bị hạn chế')
    expect(() => requireModerationSuccess({ status: 404, data: {} }, true)).toThrow('Không tìm thấy bản phân tích')
  })
  it('clears cached internal results on access denial and preserves the permission error code', async () => {
    const detail = fixture()
    const repository: ModerationRepository = {
      status: vi.fn(async () => ({ enabled: true, keyConfigured: true, model: 'test', storageState: 'READY', observeOnly: true, rankingEnabled: false, ruleVersion: 'flags-v1', pendingInProcess: 0 })),
      list: vi.fn(async () => ({ content: [detail.analysis], totalElements: 1, totalPages: 1, number: 0, size: 10 })),
      statistics: vi.fn(async () => ({ totalRecords: 1, completed: 1, needsReview: 1, highPriority: 0, failed: 0, unavailable: 0, view: 'current', asOf: '2026-11-18T00:00:00Z' })),
      detail: vi.fn(async () => { throw new AppError('Quyền truy cập bị hạn chế', 'FORBIDDEN') })
    }
    const state = createModerationState(repository, ref<string | null>('admin-test')); disposers.push(state.dispose)
    await state.load(); expect(state.page.value).not.toBeNull(); await state.open(1)
    expect(state.page.value).toBeNull(); expect(state.detail.value).toBeNull(); expect(state.errorCode.value).toBe('FORBIDDEN')
    expect(state.error.value).toContain('hạn chế'); expect(state.needsLogin.value).toBe(true)
  })
})
