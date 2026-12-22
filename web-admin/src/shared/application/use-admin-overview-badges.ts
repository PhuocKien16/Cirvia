import { ref, computed } from 'vue'
import { httpClient } from '@/core/http/client'
import { env } from '@/core/config/env'
import { registerAdminStoreCleanup, sessionGeneration } from '@/core/http/session-events'

export interface AdminOverviewSummary {
  users: { total: number; active: number; suspended: number }
  posts: { total: number; published: number; hidden: number; deleted: number }
  comments: { total: number; published: number; hidden: number; deleted: number }
  reports: {
    total: number
    PENDING: number
    REVIEWED: number
    RESOLVED: number
    DISMISSED: number
    byTargetType: { POST: number; COMMENT: number }
  }
  appeals: {
    available: boolean
    total: number
    SUBMITTED: number
    ACCEPTED: number
    REJECTED: number
  }
  moderation: {
    available: boolean
    enabled: boolean
    observeOnly: boolean
    persistencePending: number
    totalRecords: number
    completed: number
    needsReview: number
    highPriority: number
    failed: number
  }
  generatedAt: string
}

const summaryState = ref<AdminOverviewSummary | null>(null)
const backendHealth = ref<'checking' | 'healthy' | 'offline'>('checking')
const loadingOverview = ref(false)
let activePromise: Promise<void> | null = null

function clearOverviewState() {
  summaryState.value = null
  backendHealth.value = 'checking'
  loadingOverview.value = false
  activePromise = null
}

registerAdminStoreCleanup(clearOverviewState)

export function useAdminOverviewBadges() {
  const pendingReports = computed(() => summaryState.value?.reports.PENDING ?? null)
  const pendingAppeals = computed(() =>
    summaryState.value?.appeals.available ? summaryState.value.appeals.SUBMITTED : null
  )
  const needsReviewModeration = computed(() =>
    summaryState.value?.moderation.available ? summaryState.value.moderation.needsReview : null
  )
  const failedModeration = computed(() =>
    summaryState.value?.moderation.available ? summaryState.value.moderation.failed : null
  )

  const totalPendingTasks = computed(() => {
    const r = pendingReports.value ?? 0
    const a = pendingAppeals.value ?? 0
    const m = needsReviewModeration.value ?? 0
    const f = failedModeration.value ?? 0
    return r + a + m + f
  })

  async function refreshOverview(): Promise<void> {
    if (activePromise) return activePromise
    const generation = sessionGeneration()
    loadingOverview.value = true
    activePromise = (async () => {
      if (env.dataMode === 'mock') {
        backendHealth.value = 'healthy'
        loadingOverview.value = false
        activePromise = null
        return
      }
      try {
        const [healthRes, summaryRes] = await Promise.allSettled([
          httpClient.get('/health'),
          httpClient.get<AdminOverviewSummary>('/admin/dashboard/summary')
        ])
        if (generation !== sessionGeneration()) return
        backendHealth.value =
          healthRes.status === 'fulfilled' && healthRes.value.status === 200
            ? 'healthy'
            : 'offline'
        if (summaryRes.status === 'fulfilled') {
          summaryState.value = summaryRes.value.data
        }
      } catch {
        if (generation === sessionGeneration()) backendHealth.value = 'offline'
      } finally {
        if (generation === sessionGeneration()) {
          loadingOverview.value = false
          activePromise = null
        }
      }
    })()
    return activePromise
  }

  function applySummarySnapshot(snapshot: AdminOverviewSummary | null) {
    summaryState.value = snapshot
    if (snapshot) {
      backendHealth.value = 'healthy'
    }
  }

  return {
    summary: summaryState,
    backendHealth,
    loadingOverview,
    pendingReports,
    pendingAppeals,
    needsReviewModeration,
    failedModeration,
    totalPendingTasks,
    refreshOverview,
    applySummarySnapshot,
    clearOverviewState
  }
}
