import { computed } from 'vue'
import { defineStore } from 'pinia'
import { useAuthStore } from '@/app/stores/auth'
import { AdminUsersApiRepository } from '@/features/users/data/admin-users-api-repository'
import { PostsApiRepository } from '@/features/posts/data/posts-api-repository'
import { CommentsApiRepository } from '@/features/comments/data/comments-api-repository'
import { ReportsApiRepository } from '@/features/reports/data/reports-api-repository'
import { createDashboardState } from './dashboard-state'

export const useDashboard = defineStore('dashboard', () => {
  const auth = useAuthStore()
  const session = computed(() => auth.isAdmin && auth.isAuthenticated ? `${auth.user!.id}:${auth.token}` : null)
  return createDashboardState({ users: new AdminUsersApiRepository(), posts: new PostsApiRepository(),
    comments: new CommentsApiRepository(), reports: new ReportsApiRepository() }, session)
})
