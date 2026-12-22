import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import { ref } from 'vue'
import { createDashboardState } from '@/features/dashboard/application/dashboard-state'
import { createWorkflowState } from '@/features/enforcement/application/workflow-state'
import type { Appeal, EnforcementRepository } from '@/features/enforcement/domain/enforcement'
import { AxiosError, type InternalAxiosRequestConfig } from 'axios'
import { useAuthStore } from '@/app/stores/auth'
import { httpClient } from '@/core/http/client'
import { sanitizeInternalRedirect, TOKEN_KEY } from '@/core/http/session-events'
import { ReportsApiRepository } from '@/features/reports/data/reports-api-repository'
import { createAuditState } from '@/features/audit/application/use-audit'
import { AuditApiRepository } from '@/features/audit/data/audit-api-repository'
import type { AuditEvent, AuditPage } from '@/features/audit/domain/audit'

const original = httpClient.defaults.adapter
const response = (config: InternalAxiosRequestConfig, data: unknown, status = 200, headers = {}) =>
  ({ config, data, status, headers, statusText: '' })

beforeEach(() => {
  setActivePinia(createPinia())
  vi.stubGlobal('window', {})
  for (const name of ['localStorage', 'sessionStorage']) {
    const values = new Map<string, string>()
    vi.stubGlobal(name, {
      getItem: (key: string) => values.get(key) ?? null,
      setItem: (key: string, value: string) => values.set(key, value),
      removeItem: (key: string) => values.delete(key)
    })
  }
  sessionStorage.setItem(TOKEN_KEY, 'session-a')
})

afterEach(() => {
  httpClient.defaults.adapter = original
  vi.unstubAllGlobals()
})

describe('T34 admin session', () => {
  it.each([401, 403])('invalidates only once on session failure %i, including accepted HTTP statuses', async status => {
    const auth = useAuthStore()
    httpClient.defaults.adapter = async config => response(config, {}, status,
      status === 403 ? { 'x-cirvia-auth-error': 'SESSION_REQUIRED' } : {})
    const get = () => httpClient.get('/admin/users', { validateStatus: () => true })
    const results = await Promise.allSettled([get(), get()])
    expect(results.map(r => r.status === 'rejected' && r.reason.code)).toEqual(['UNAUTHORIZED', 'STALE_SESSION'])
    expect(auth.sessionNotice).toBeTruthy()
    expect(sessionStorage.getItem(TOKEN_KEY)).toBeNull()
  })

  it('retains the session on ordinary 403, network failure and failed login requests', async () => {
    const auth = useAuthStore()
    httpClient.defaults.adapter = async config => {
      if (config.url === '/auth/me') throw new AxiosError('offline', 'ERR_NETWORK', config)
      const r = response(config, {}, config.url === '/auth/login' ? 401 : 403)
      throw new AxiosError('denied', 'ERR_BAD_REQUEST', config, null, r)
    }
    await expect(httpClient.get('/admin/posts')).rejects.toMatchObject({ status: 403 })
    await expect(httpClient.post('/auth/login')).rejects.toMatchObject({ status: 401 })
    expect(await auth.verifySession()).toBe(false)
    expect(auth.isInitialized).toBe(false)
    expect(auth.token).toBe('session-a')
    expect(auth.sessionNotice).toBeNull()
  })

  it('revokes the original token once, discards in-flight verification and ignores late 401s', async () => {
    const auth = useAuthStore()
    const sent: unknown[] = []
    let finish!: () => void
    const ready = new Promise<void>(resolve => { finish = resolve })
    httpClient.defaults.adapter = async config => {
      if (config.url === '/auth/logout') {
        sent.push(config.headers.Authorization)
        return response(config, null, 204)
      }
      if (config.url === '/auth/login') return response(config, { token: 'session-b', user: { role: 'ADMIN', id: 2 } })
      await ready
      if (config.url === '/auth/me') return response(config, { role: 'ADMIN', id: 1 })
      throw new AxiosError('expired', 'ERR_BAD_REQUEST', config, null, response(config, {}, 401))
    }
    const verifying = auth.verifySession()
    const old = httpClient.get('/admin/users')
    await Promise.all([auth.logout(), auth.logout()])
    expect(sent).toEqual(['Bearer session-a'])
    expect(await auth.login('test', 'fixture')).toBe(true)
    finish()
    await expect(old).rejects.toMatchObject({ code: 'STALE_SESSION' })
    expect(await verifying).toBe(false)
    expect(auth.user?.id).toBe(2)
    expect(auth.token).toBe('session-b')
  })

  it('rejects login loops, external targets and legacy persistent tokens', () => {
    for (const value of ['/login', '/LOGIN', '//external.invalid', '/reports/../login', '/\\\\host']) {
      expect(sanitizeInternalRedirect(value)).toBeNull()
    }
    expect(sanitizeInternalRedirect('/appeals?status=SUBMITTED')).toBe('/appeals?status=SUBMITTED')
    sessionStorage.removeItem(TOKEN_KEY)
    localStorage.setItem(TOKEN_KEY, 'legacy')
    expect(useAuthStore().token).toBeNull()
    expect(localStorage.getItem(TOKEN_KEY)).toBeNull()
  })
})

describe('T34 read models', () => {
  it('reads global report distributions beyond a single page', async () => {
    const counts = { total: 65, PENDING: 65, REVIEWED: 0, RESOLVED: 0, DISMISSED: 0, byTargetType: { POST: 41, COMMENT: 24 } }
    httpClient.defaults.adapter = async config => {
      expect(config.url).toBe('/admin/reports/statistics')
      return response(config, counts)
    }
    expect(await new ReportsApiRepository().statistics()).toEqual(counts)
  })

  it('sends all audit filters and projects only authorized fields', async () => {
    const params = { page: 1, size: 10, actionType: 'REPORT_REVIEW', targetType: 'REPORT', q: 'test',
      actorId: '1', from: '2026-01-01T00:00:00Z', to: '2027-01-01T00:00:00Z' } as const
    const row = { eventKey: 'AE-1', actorId: 1, actor: { id: 1, displayName: 'Test', email: 'omit' },
      actionType: 'REPORT_REVIEW', targetType: 'REPORT', targetId: 2, eventSource: 'AUDIT_EVENT',
      occurredAt: params.from, privateNote: 'omit' }
    httpClient.defaults.adapter = async config => {
      expect(config.method).toBe('get')
      if (config.url === '/admin/audit-events') {
        expect(config.params).toEqual(params)
        return response(config, { number: 1, size: 10, totalPages: 2, totalElements: 11, content: [row] })
      }
      return response(config, row)
    }
    const repo = new AuditApiRepository()
    const page = await repo.list(params)
    expect(JSON.stringify(page)).not.toContain('omit')
    expect(await repo.detail('AE-1')).toEqual(page.content[0])
    await expect(repo.detail('AE-2')).rejects.toMatchObject({ code: 'INVALID_RESPONSE' })
  })

  it('ignores stale pages, closed drawers and session changes', async () => {
    const session = ref<string | null>('a')
    let resolve!: (page: AuditPage) => void
    const late = new Promise<AuditPage>(done => { resolve = done })
    const page = { content: [], size: 20, number: 0, totalElements: 0, totalPages: 0 }
    const state = createAuditState({
      list: async q => q.q ? late : page,
      detail: async key => ({ eventKey: key }) as AuditEvent
    }, session)
    const old = state.load({ q: 'old', page: 0, size: 20 })
    await state.load({ page: 0, size: 20 })
    resolve({ ...page, totalElements: 12 })
    await old
    expect(state.page.value).toEqual(page)
    const pending = state.open('AE-1')
    state.close()
    await pending
    expect(state.detail.value).toBeNull()
    await state.open('AE-2')
    session.value = null
    expect(state.detail.value).toBeNull()
    expect(state.page.value).toBeNull()
  })
})

describe('T34 summary and review workflows', () => {
  it('uses aggregate counts even if the recent page is unavailable', async () => {
    const content = { total: 24, published: 21, hidden: 2, deleted: 1 }
    const summary = {
      users: { total: 4, active: 3, suspended: 1 }, posts: content, comments: content,
      reports: { total: 65, PENDING: 60, REVIEWED: 2, RESOLVED: 2, DISMISSED: 1, byTargetType: { POST: 41, COMMENT: 24 } },
      appeals: { available: true, total: 6, SUBMITTED: 3, ACCEPTED: 2, REJECTED: 1 },
      moderation: { available: true, enabled: false, observeOnly: true, persistencePending: 0,
        totalRecords: 5, completed: 4, needsReview: 2, highPriority: 1, failed: 1 },
      generatedAt: '2026-01-01T00:00:00Z'
    }
    const legacy = vi.fn()
    const snapshot = vi.fn()
    const state = createDashboardState({
      summary: { fetch: async () => summary },
      posts: { list: legacy }, comments: { list: legacy }, users: { list: legacy },
      reports: { statistics: legacy, list: vi.fn().mockRejectedValue(new Error('offline')) }
    }, ref('session'), snapshot)
    await state.load()
    expect(state.reportTypes.value).toEqual({ POST: 41, COMMENT: 24 })
    expect(state.counts.value.pending).toBe(60)
    expect(state.pendingWork.value).toMatchObject({ pendingAppeals: 3, needsReview: 2, failedJobs: 1 })
    expect(state.errors.value.recent).toBeTruthy()
    expect(snapshot).toHaveBeenCalledWith(summary)
    expect(legacy).not.toHaveBeenCalled()
    state.dispose()
  })

  const pending = { appeal: { id: 1, revision: 0, status: 'SUBMITTED' } } as Appeal
  function appeals() {
    const repo: EnforcementRepository = {
      act: vi.fn(), history: vi.fn(), current: vi.fn(), review: vi.fn(),
      appeals: vi.fn().mockResolvedValue({ content: [pending], number: 1, size: 10, totalElements: 11, totalPages: 2 }),
      appealStatistics: vi.fn().mockResolvedValue({ total: 11, SUBMITTED: 11, ACCEPTED: 0, REJECTED: 0 })
    }
    const session = ref<string | null>('a')
    const state = createWorkflowState(repo, session)
    return { state, repo, session }
  }

  it('requires a public reason and verifies the review receipt before success', async () => {
    const { state, repo } = appeals()
    state.reason.value = '  '
    expect(await state.review(pending, 'ACCEPTED')).toBe(false)
    expect(repo.review).not.toHaveBeenCalled()
    state.reason.value = ' context '
    vi.mocked(repo.review).mockResolvedValue(pending)
    expect(await state.review(pending, 'ACCEPTED')).toBe(false)
    expect(state.error.value).toBeTruthy()
    expect(repo.appeals).not.toHaveBeenCalled()
  })

  it('blocks duplicate reviews, moves back from an empty final page and clears filters on logout', async () => {
    const { state, repo, session } = appeals()
    state.keyword.value = 'fixture'
    state.targetType.value = 'POST'
    await state.list(1)
    state.reason.value = ' reviewed '
    state.note.value = ' internal '
    vi.mocked(repo.review).mockResolvedValue({ appeal: { id: 1, status: 'REJECTED', revision: 1 } } as Appeal)
    vi.mocked(repo.appeals).mockRejectedValueOnce(new Error('offline'))
    const result = await Promise.all([state.review(pending, 'REJECTED'), state.review(pending, 'REJECTED')])
    expect(result).toEqual([true, false])
    expect(repo.review).toHaveBeenCalledOnce()
    expect(repo.review).toHaveBeenCalledWith(1, expect.objectContaining({
      expectedRevision: 0, outcome: 'REJECTED', reason: 'reviewed', privateNote: 'internal'
    }))
    expect(repo.appeals).toHaveBeenLastCalledWith('SUBMITTED', 0, { targetType: 'POST', q: 'fixture', size: 10 })
    expect(state.appeals.value).toBeNull()
    expect(state.error.value).toBeTruthy()
    session.value = null
    expect(state.keyword.value).toBe('')
    expect(state.note.value).toBe('')
    expect(state.appealStatistics.value).toBeNull()
  })
})
