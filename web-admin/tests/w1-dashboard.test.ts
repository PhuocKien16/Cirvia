import { afterEach, describe, expect, it, vi } from 'vitest'
import { ref } from 'vue'
import { AppError } from '../src/core/errors/app-error'
import { createDashboardState, type DashboardSources } from '../src/features/dashboard/application/dashboard-state'
import type { AdminUser } from '../src/features/users/domain/admin-user'
import type { PostRecord } from '../src/features/posts/domain/post'
import type { CommentRecord } from '../src/features/comments/domain/comment'
import type { ReportRecord, ReportsStatistics } from '../src/features/reports/domain/report'
import type { ContentPage } from '../src/shared/domain/content-page'

const user = (id = 1): AdminUser => ({ id, displayName: `Người dùng ${id}`, email: `user${id}@test.invalid`, role: 'USER', status: 'ACTIVE', createdAt: null, bio: null, avatarId: null })
const post: PostRecord = { id: 1, authorId: 1, authorDisplayName: 'Tác giả thử', authorAvatarId: null, text: 'Nội dung thử', visibility: 'PUBLISHED', createdAt: null, media: [], imageUrl: null, locationName: null, likeCount: 0, commentCount: 0 }
const comment: CommentRecord = { id: 1, authorId: 1, authorDisplayName: 'Tác giả thử', authorAvatarId: null, text: 'Bình luận thử', visibility: 'PUBLISHED', createdAt: null, postId: 1, parentCommentId: null }
const report = (id = 1, targetType: ReportRecord['targetType'] = 'POST'): ReportRecord => ({ id, targetType, reporterId: 1, reporterDisplayName: 'Người báo cáo thử', targetId: 1, targetSnippet: null, targetAuthorId: null, targetAuthorDisplayName: null, reason: 'SPAM', detail: null, state: 'PENDING', reviewedById: null, reviewedAt: null, resolutionNote: null, createdAt: null })
const page = <T>(content: T[], totalElements = content.length, size = 50): ContentPage<T> => ({ content, totalElements, size, number: 0, totalPages: Math.ceil(totalElements / size) })
const stats: ReportsStatistics = { total: 3, PENDING: 3, REVIEWED: 0, RESOLVED: 0, DISMISSED: 0 }
const disposers: (() => void)[] = []
function fixture() {
  const sources: DashboardSources = {
    users: { list: vi.fn(async () => [user(1), user(2)]) },
    posts: { list: vi.fn(async () => page([post], 4251, 1)) },
    comments: { list: vi.fn(async () => page([comment], 9620, 1)) },
    reports: { statistics: vi.fn(async () => ({ ...stats })), list: vi.fn(async () => page([report(1), report(2, 'COMMENT'), report(3, 'COMMENT')])) }
  }
  const session = ref<string | null>('test-admin-session-A')
  const state = createDashboardState(sources, session)
  disposers.push(state.dispose)
  return { sources, session, state }
}
function deferred<T>() {
  let resolve!: (value: T) => void, reject!: (reason: unknown) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}
afterEach(() => disposers.splice(0).forEach(dispose => dispose()))

describe('W1 actual dashboard data', () => {
  it('uses global metadata totals rather than the loaded content page length', async () => {
    const { sources, state } = fixture()
    await state.load()
    expect(state.counts.value).toEqual({ users: 2, posts: 4251, comments: 9620, pending: 3 })
    expect(sources.posts.list).toHaveBeenCalledWith({ page: 0, size: 1, q: '', visibility: null })
    expect(sources.comments.list).toHaveBeenCalledWith({ page: 0, size: 1, q: '', visibility: null })
    expect(state.loadedAt.value).toBeInstanceOf(Date)
  })
  it('aggregates report targets only when the bounded response contains the complete dataset', async () => {
    const { sources, state } = fixture()
    await state.load()
    expect(state.reportTypes.value).toEqual({ POST: 1, COMMENT: 2 })
    expect(state.recent.value.map(row => row.id)).toEqual([1, 2, 3])
    expect(sources.reports.list).toHaveBeenCalledTimes(1)
    expect(sources.reports.list).toHaveBeenCalledWith({ page: 0, size: 50, state: null })
  })
  it('keeps recent reports but does not aggregate or fetch unbounded pages for a large dataset', async () => {
    const { sources, state } = fixture()
    vi.mocked(sources.reports.list).mockResolvedValue(page([report()], 135))
    await state.load()
    expect(state.reportTypes.value).toBeNull()
    expect(state.recent.value).toHaveLength(1)
    expect(sources.reports.list).toHaveBeenCalledTimes(1)
  })
  it('rejects a supposedly single page that omits rows from the distribution', async () => {
    const { sources, state } = fixture()
    vi.mocked(sources.reports.list).mockResolvedValue(page([report()], 3))
    await state.load()
    expect(state.reportTypes.value).toBeNull()
  })
  it('does not treat duplicate report IDs as a complete distribution', async () => {
    const { sources, state } = fixture()
    vi.mocked(sources.reports.list).mockResolvedValue(page([report(1), report(1), report(2)]))
    await state.load()
    expect(state.reportTypes.value).toBeNull()
  })
  it('does not render a misleading donut when concurrent status counts disagree', async () => {
    const { sources, state } = fixture()
    vi.mocked(sources.reports.statistics).mockResolvedValue({ ...stats, total: 10 })
    await state.load()
    expect(state.reports.value).toBeNull()
    expect(state.counts.value.pending).toBeNull()
    expect(state.errors.value.reports).toContain('vừa thay đổi')
    expect(state.loadedAt.value).toBeNull()
  })
  it('clears stale failed counts while preserving independently successful sections', async () => {
    const { sources, state } = fixture()
    await state.load()
    vi.mocked(sources.posts.list).mockRejectedValue(new AppError('Network Error', 'NETWORK_ERROR'))
    await state.load()
    expect(state.counts.value).toEqual({ users: 2, posts: null, comments: 9620, pending: 3 })
    expect(state.error.value).toBeTruthy()
    expect(state.loadedAt.value).toBeNull()
    vi.mocked(sources.posts.list).mockResolvedValue(page([post], 7000, 1))
    await state.load()
    expect(state.counts.value.posts).toBe(7000)
    expect(state.error.value).toBeNull()
  })
  it('clears every private section on authorization denial', async () => {
    const { sources, state } = fixture()
    await state.load()
    vi.mocked(sources.reports.statistics).mockRejectedValue(new AppError('Denied', 'FORBIDDEN'))
    await state.load()
    expect(state.needsLogin.value).toBe(true)
    expect(state.counts.value).toEqual({ users: null, posts: null, comments: null, pending: null })
    expect(state.reports.value).toBeNull()
    expect(state.recent.value).toEqual([])
    expect(state.reportTypes.value).toBeNull()
  })
  it('discards late responses after logout', async () => {
    const { sources, state, session } = fixture(), delayed = deferred<AdminUser[]>()
    vi.mocked(sources.users.list).mockReturnValueOnce(delayed.promise)
    const request = state.load()
    session.value = null
    delayed.resolve([user(7)])
    await request
    expect(state.counts.value.users).toBeNull()
    expect(state.recent.value).toEqual([])
    expect(state.loading.value).toBe(false)
  })
  it('ignores an old account denial after the next account has loaded', async () => {
    const { sources, state, session } = fixture(), delayed = deferred<AdminUser[]>()
    vi.mocked(sources.users.list).mockReturnValueOnce(delayed.promise)
    const old = state.load()
    session.value = 'test-admin-session-B'
    await state.load()
    delayed.reject(new AppError('Old session denied', 'FORBIDDEN'))
    await old
    expect(state.counts.value.users).toBe(2)
    expect(state.needsLogin.value).toBe(false)
    expect(state.error.value).toBeNull()
  })
  it('coalesces concurrent refreshes and allows a later explicit refresh', async () => {
    const { sources, state } = fixture()
    const first = state.load()
    expect(state.load()).toBe(first)
    await first
    expect(sources.users.list).toHaveBeenCalledTimes(1)
    await state.load()
    expect(sources.users.list).toHaveBeenCalledTimes(2)
  })
  it('uses genuine zero counts for empty responses', async () => {
    const { sources, state } = fixture()
    vi.mocked(sources.users.list).mockResolvedValue([])
    vi.mocked(sources.posts.list).mockResolvedValue(page([], 0, 1))
    vi.mocked(sources.comments.list).mockResolvedValue(page([], 0, 1))
    vi.mocked(sources.reports.statistics).mockResolvedValue({ total: 0, PENDING: 0, REVIEWED: 0, RESOLVED: 0, DISMISSED: 0 })
    vi.mocked(sources.reports.list).mockResolvedValue(page([]))
    await state.load()
    expect(state.counts.value).toEqual({ users: 0, posts: 0, comments: 0, pending: 0 })
    expect(state.reportTypes.value).toEqual({ POST: 0, COMMENT: 0 })
    expect(state.recentLoaded.value).toBe(true)
    expect(state.error.value).toBeNull()
  })
  it('does not request private data without a current admin session', async () => {
    const { sources, state, session } = fixture()
    session.value = null
    await state.load()
    expect(sources.users.list).not.toHaveBeenCalled()
    expect(sources.reports.list).not.toHaveBeenCalled()
    expect(state.counts.value.pending).toBeNull()
  })
})
