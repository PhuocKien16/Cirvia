import { computed } from 'vue'
import { defineStore } from 'pinia'
import { useAuthStore } from '@/app/stores/auth'
import { DashboardActivityApiRepository } from '../data/dashboard-activity-api-repository'
import { createDashboardActivityState } from './dashboard-activity-state'

export const useDashboardActivity = defineStore('dashboard-activity', () => {
  const auth = useAuthStore()
  const session = computed(() => auth.isAdmin && auth.isAuthenticated ? `${auth.user!.id}:${auth.token}` : null)
  return createDashboardActivityState(new DashboardActivityApiRepository(), session)
})
