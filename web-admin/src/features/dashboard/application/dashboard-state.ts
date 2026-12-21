import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { userStatistics, type AdminUsersRepository } from '@/features/users/domain/admin-user'
import type { ContentRepository } from '@/shared/domain/content-page'
import type { PostRecord } from '@/features/posts/domain/post'
import type { CommentRecord } from '@/features/comments/domain/comment'
import type { ReportRecord, ReportsRepository, ReportsStatistics } from '@/features/reports/domain/report'

export interface DashboardSources {
  users: Pick<AdminUsersRepository, 'list'>
  posts: Pick<ContentRepository<PostRecord>, 'list'>
  comments: Pick<ContentRepository<CommentRecord>, 'list'>
  reports: ReportsRepository
}
type Counts = { users: number | null; posts: number | null; comments: number | null; pending: number | null }
type Section = 'users' | 'posts' | 'comments' | 'reports' | 'recent'
export function createDashboardState(sources: DashboardSources, session: Readonly<Ref<string | null>>) {
  const counts = shallowRef<Counts>({ users: null, posts: null, comments: null, pending: null })
  const users = shallowRef<ReturnType<typeof userStatistics> | null>(null)
  const reports = shallowRef<ReportsStatistics | null>(null)
  const reportTypes = shallowRef<{ POST: number; COMMENT: number } | null>(null)
  const recent = shallowRef<ReportRecord[]>([]), recentLoaded = ref(false)
  const loading = ref(false), loadedAt = shallowRef<Date | null>(null), needsLogin = ref(false)
  const errors = shallowRef<Partial<Record<Section, string>>>({}), error = ref<string | null>(null)
  let generation = 0, pending: Promise<void> | null = null
  function resetData() {
    counts.value = { users: null, posts: null, comments: null, pending: null }
    users.value = reports.value = reportTypes.value = null
    recent.value = []; recentLoaded.value = false; loadedAt.value = null
    errors.value = {}; error.value = null; needsLogin.value = false
  }
  function clear() { generation++; pending = null; loading.value = false; resetData() }
  const stop = watch(session, clear, { flush: 'sync' })
  const unauthorized = (failure: unknown) => failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
  const failureText = (failure: unknown) => failure instanceof AppError && failure.code !== 'NETWORK_ERROR'
    ? failure.message : 'Không tải được số liệu. Vui lòng thử lại.'
  function load(): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    if (pending) return pending
    const epoch = generation, key = session.value
    resetData(); loading.value = true
    const query = { page: 0, size: 1, q: '', visibility: null }
    const request = (async () => {
      const results = await Promise.allSettled([
        sources.users.list(), sources.posts.list(query), sources.comments.list(query),
        sources.reports.statistics(), sources.reports.list({ page: 0, size: 50, state: null })
      ] as const)
      if (epoch !== generation || key !== session.value) return
      if (results.some(result => result.status === 'rejected' && unauthorized(result.reason))) {
        clear(); needsLogin.value = true; error.value = 'Phiên đăng nhập không còn quyền quản trị. Vui lòng đăng nhập lại.'
        return
      }
      const sections: Section[] = ['users', 'posts', 'comments', 'reports', 'recent']
      const failures: Partial<Record<Section, string>> = {}
      results.forEach((result, index) => { if (result.status === 'rejected') failures[sections[index]] = failureText(result.reason) })
      const [userResult, postResult, commentResult, reportResult, recentResult] = results
      const nextCounts: Counts = { users: null, posts: null, comments: null, pending: null }
      if (userResult.status === 'fulfilled') { users.value = userStatistics(userResult.value); nextCounts.users = users.value.total }
      if (postResult.status === 'fulfilled') nextCounts.posts = postResult.value.totalElements
      if (commentResult.status === 'fulfilled') nextCounts.comments = commentResult.value.totalElements
      if (reportResult.status === 'fulfilled') {
        const value = reportResult.value
        if (value.PENDING + value.REVIEWED + value.RESOLVED + value.DISMISSED === value.total) {
          reports.value = value; nextCounts.pending = value.PENDING
        } else failures.reports = 'Số liệu báo cáo vừa thay đổi. Vui lòng làm mới để đối chiếu.'
      }
      if (recentResult.status === 'fulfilled') {
        const page = recentResult.value
        recent.value = page.content.slice(0, 5); recentLoaded.value = true
        // Only one bounded request. A partial page is never a system-wide distribution.
        if (page.number === 0 && page.totalPages <= 1 && page.content.length === page.totalElements && new Set(page.content.map(row => row.id)).size === page.totalElements) {
          const distribution = { POST: 0, COMMENT: 0 }
          for (const row of page.content) distribution[row.targetType]++
          reportTypes.value = distribution
        }
      }
      counts.value = nextCounts; errors.value = failures
      if (Object.keys(failures).length) error.value = 'Một số số liệu chưa tải được. Hãy làm mới để thử lại.'
      else loadedAt.value = new Date()
      loading.value = false; pending = null
    })()
    pending = request
    return request
  }
  return { counts, users, reports, reportTypes, recent, recentLoaded, loading, loadedAt, errors, error, needsLogin, load, clear, dispose: stop }
}
