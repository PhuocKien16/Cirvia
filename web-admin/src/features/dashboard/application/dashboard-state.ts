import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { userStatistics, type AdminUsersRepository } from '@/features/users/domain/admin-user'
import type { ContentRepository } from '@/shared/domain/content-page'
import type { PostRecord } from '@/features/posts/domain/post'
import type { CommentRecord } from '@/features/comments/domain/comment'
import type {
  ReportRecord,
  ReportsRepository,
  ReportsStatistics
} from '@/features/reports/domain/report'
import type { AdminOverviewSummary } from '@/shared/application/use-admin-overview-badges'

export interface DashboardSummarySource {
  fetch(): Promise<AdminOverviewSummary>
}

export interface DashboardPendingSummary {
  appealsAvailable: boolean
  pendingAppeals: number | null
  moderationAvailable: boolean
  moderationEnabled: boolean
  persistencePending: number
  needsReview: number | null
  highPriority: number | null
  failedJobs: number | null
}

export interface DashboardSources {
  users: Pick<AdminUsersRepository, 'list'>
  posts: Pick<ContentRepository<PostRecord>, 'list'>
  comments: Pick<ContentRepository<CommentRecord>, 'list'>
  reports: ReportsRepository
  summary?: DashboardSummarySource
}

type Counts = {
  users: number | null
  posts: number | null
  comments: number | null
  pending: number | null
}
type Section = 'users' | 'posts' | 'comments' | 'reports' | 'recent'

const EMPTY_PENDING: DashboardPendingSummary = {
  appealsAvailable: false,
  pendingAppeals: null,
  moderationAvailable: false,
  moderationEnabled: false,
  persistencePending: 0,
  needsReview: null,
  highPriority: null,
  failedJobs: null
}

export function createDashboardState(
  sources: DashboardSources,
  session: Readonly<Ref<string | null>>,
  onSummaryLoaded?: (snapshot: AdminOverviewSummary | null) => void
) {
  const counts = shallowRef<Counts>({
    users: null,
    posts: null,
    comments: null,
    pending: null
  })
  const users = shallowRef<{ total: number; active: number; suspended: number } | null>(null)
  const reports = shallowRef<ReportsStatistics | null>(null)
  const reportTypes = shallowRef<{ POST: number; COMMENT: number } | null>(null)
  const pendingWork = shallowRef<DashboardPendingSummary>({ ...EMPTY_PENDING })
  const recent = shallowRef<ReportRecord[]>([])
  const recentLoaded = ref(false)
  const loading = ref(false)
  const loadedAt = shallowRef<Date | null>(null)
  const needsLogin = ref(false)
  const errors = shallowRef<Partial<Record<Section, string>>>({})
  const error = ref<string | null>(null)

  let generation = 0
  let pending: Promise<void> | null = null

  function resetData() {
    counts.value = { users: null, posts: null, comments: null, pending: null }
    users.value = null
    reports.value = null
    reportTypes.value = null
    pendingWork.value = { ...EMPTY_PENDING }
    recent.value = []
    recentLoaded.value = false
    loadedAt.value = null
    errors.value = {}
    error.value = null
    needsLogin.value = false
  }

  function clear() {
    generation++
    pending = null
    loading.value = false
    resetData()
  }

  const stop = watch(session, clear, { flush: 'sync' })

  const unauthorized = (failure: unknown) =>
    failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)

  const failureText = (failure: unknown) =>
    failure instanceof AppError && failure.code !== 'NETWORK_ERROR'
      ? failure.message
      : 'Không tải được số liệu. Vui lòng thử lại.'

  function applyReportStatistics(
    value: ReportsStatistics,
    nextCounts: Counts,
    failures: Partial<Record<Section, string>>
  ) {
    if (value.PENDING + value.REVIEWED + value.RESOLVED + value.DISMISSED === value.total) {
      reports.value = value
      nextCounts.pending = value.PENDING
      if (
        value.byTargetType &&
        value.byTargetType.POST + value.byTargetType.COMMENT === value.total
      ) {
        reportTypes.value = {
          POST: value.byTargetType.POST,
          COMMENT: value.byTargetType.COMMENT
        }
      }
    } else {
      failures.reports = 'Số liệu báo cáo vừa thay đổi. Vui lòng làm mới để đối chiếu.'
    }
  }

  function load(): Promise<void> {
    if (!session.value) {
      clear()
      return Promise.resolve()
    }
    if (pending) return pending
    const epoch = generation
    const key = session.value
    resetData()
    loading.value = true

    const request = (async () => {
      if (sources.summary) {
        const [summaryRes, recentRes] = await Promise.allSettled([
          sources.summary.fetch(),
          sources.reports.list({ page: 0, size: 10, state: null })
        ] as const)
        if (epoch !== generation || key !== session.value) return
        if (
          (summaryRes.status === 'rejected' && unauthorized(summaryRes.reason)) ||
          (recentRes.status === 'rejected' && unauthorized(recentRes.reason))
        ) {
          clear()
          needsLogin.value = true
          error.value = 'Phiên đăng nhập không còn quyền quản trị. Vui lòng đăng nhập lại.'
          return
        }

        const failures: Partial<Record<Section, string>> = {}
        const nextCounts: Counts = { users: null, posts: null, comments: null, pending: null }

        if (summaryRes.status === 'fulfilled') {
          const snap = summaryRes.value
          onSummaryLoaded?.(snap)
          users.value = {
            total: snap.users.total,
            active: snap.users.active,
            suspended: snap.users.suspended
          }
          nextCounts.users = snap.users.total
          nextCounts.posts = snap.posts.total
          nextCounts.comments = snap.comments.total
          applyReportStatistics(snap.reports, nextCounts, failures)
          pendingWork.value = {
            appealsAvailable: snap.appeals.available,
            pendingAppeals: snap.appeals.available ? snap.appeals.SUBMITTED : null,
            moderationAvailable: snap.moderation.available,
            moderationEnabled: snap.moderation.enabled,
            persistencePending: snap.moderation.persistencePending,
            needsReview: snap.moderation.available ? snap.moderation.needsReview : null,
            highPriority: snap.moderation.available ? snap.moderation.highPriority : null,
            failedJobs: snap.moderation.available ? snap.moderation.failed : null
          }
        } else {
          const msg = failureText(summaryRes.reason)
          failures.users = msg
          failures.posts = msg
          failures.comments = msg
          failures.reports = msg
        }

        if (recentRes.status === 'fulfilled') {
          recent.value = recentRes.value.content.slice(0, 6)
          recentLoaded.value = true
        } else {
          failures.recent = failureText(recentRes.reason)
        }

        counts.value = nextCounts
        errors.value = failures
        if (Object.keys(failures).length) {
          error.value = 'Một số số liệu chưa tải được. Hãy làm mới để thử lại.'
        } else {
          loadedAt.value = new Date()
        }
        loading.value = false
        pending = null
        return
      }

      // Legacy / individual repository sources path (preserves full test compatibility)
      const query = { page: 0, size: 1, q: '', visibility: null }
      const results = await Promise.allSettled([
        sources.users.list(),
        sources.posts.list(query),
        sources.comments.list(query),
        sources.reports.statistics(),
        sources.reports.list({ page: 0, size: 50, state: null })
      ] as const)
      if (epoch !== generation || key !== session.value) return
      if (results.some((result) => result.status === 'rejected' && unauthorized(result.reason))) {
        clear()
        needsLogin.value = true
        error.value = 'Phiên đăng nhập không còn quyền quản trị. Vui lòng đăng nhập lại.'
        return
      }
      const sections: Section[] = ['users', 'posts', 'comments', 'reports', 'recent']
      const failures: Partial<Record<Section, string>> = {}
      results.forEach((result, index) => {
        if (result.status === 'rejected') failures[sections[index]] = failureText(result.reason)
      })
      const [userResult, postResult, commentResult, reportResult, recentResult] = results
      const nextCounts: Counts = { users: null, posts: null, comments: null, pending: null }
      if (userResult.status === 'fulfilled') {
        const stats = userStatistics(userResult.value)
        users.value = stats
        nextCounts.users = stats.total
      }
      if (postResult.status === 'fulfilled') nextCounts.posts = postResult.value.totalElements
      if (commentResult.status === 'fulfilled') {
        nextCounts.comments = commentResult.value.totalElements
      }
      if (reportResult.status === 'fulfilled') {
        applyReportStatistics(reportResult.value, nextCounts, failures)
      }
      if (recentResult.status === 'fulfilled') {
        const page = recentResult.value
        recent.value = page.content.slice(0, 5)
        recentLoaded.value = true
        // Use bounded single-page fallback only if authoritative backend byTargetType was not supplied
        if (
          !reportTypes.value &&
          page.number === 0 &&
          page.totalPages <= 1 &&
          page.content.length === page.totalElements &&
          new Set(page.content.map((row) => row.id)).size === page.totalElements
        ) {
          const distribution = { POST: 0, COMMENT: 0 }
          for (const row of page.content) distribution[row.targetType]++
          reportTypes.value = distribution
        }
      }
      counts.value = nextCounts
      errors.value = failures
      if (Object.keys(failures).length) {
        error.value = 'Một số số liệu chưa tải được. Hãy làm mới để thử lại.'
      } else {
        loadedAt.value = new Date()
      }
      loading.value = false
      pending = null
    })()

    pending = request
    return request
  }

  return {
    counts,
    users,
    reports,
    reportTypes,
    pendingWork,
    recent,
    recentLoaded,
    loading,
    loadedAt,
    errors,
    error,
    needsLogin,
    load,
    clear,
    dispose: stop
  }
}
