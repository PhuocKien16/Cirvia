import { computed } from 'vue'
import { defineStore } from 'pinia'
import { useAuthStore } from '@/app/stores/auth'
import { httpClient } from '@/core/http/client'
import { env } from '@/core/config/env'
import { registerAdminStoreCleanup } from '@/core/http/session-events'
import { requireContentSuccess } from '@/shared/data/content-api'
import { AdminUsersApiRepository } from '@/features/users/data/admin-users-api-repository'
import { PostsApiRepository } from '@/features/posts/data/posts-api-repository'
import { CommentsApiRepository } from '@/features/comments/data/comments-api-repository'
import { ReportsApiRepository } from '@/features/reports/data/reports-api-repository'
import {
  useAdminOverviewBadges,
  type AdminOverviewSummary
} from '@/shared/application/use-admin-overview-badges'
import { createDashboardState } from './dashboard-state'

export const useDashboard = defineStore('dashboard', () => {
  const auth = useAuthStore()
  const { applySummarySnapshot } = useAdminOverviewBadges()
  const session = computed(() =>
    auth.isAdmin && auth.isAuthenticated ? `${auth.user!.id}:${auth.token}` : null
  )

  const summarySource =
    env.dataMode === 'api'
      ? {
          async fetch(): Promise<AdminOverviewSummary> {
            const response = await httpClient.get<AdminOverviewSummary>(
              '/admin/dashboard/summary',
              { validateStatus: () => true }
            )
            requireContentSuccess(response)
            return response.data
          }
        }
      : undefined

  const state = createDashboardState(
    {
      users: new AdminUsersApiRepository(),
      posts: new PostsApiRepository(),
      comments: new CommentsApiRepository(),
      reports: new ReportsApiRepository(),
      summary: summarySource
    },
    session,
    applySummarySnapshot
  )

  registerAdminStoreCleanup(() => state.clear())

  return state
})
