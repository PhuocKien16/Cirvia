import { computed } from 'vue'
import { defineStore } from 'pinia'
import { useAuthStore } from '@/app/stores/auth'
import { AdminUsersApiRepository } from '../data/admin-users-api-repository'
import { createAdminUsersState } from './admin-users-state'

export const useAdminUsers = defineStore('admin-users', () => {
  const auth = useAuthStore()
  const session = computed(() => auth.isAdmin && auth.isAuthenticated ? `${auth.user!.id}:${auth.token}` : null)
  return createAdminUsersState(new AdminUsersApiRepository(), session)
})
