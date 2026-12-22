import { useAuthStore } from '@/app/stores/auth'
import { storeToRefs } from 'pinia'

export function useAuth() {
  const authStore = useAuthStore()
  const { user, loading, errorMessage, sessionNotice, isAuthenticated, isAdmin } =
    storeToRefs(authStore)

  return {
    user,
    loading,
    errorMessage,
    sessionNotice,
    isAuthenticated,
    isAdmin,
    login: authStore.login,
    logout: authStore.logout,
    checkHealth: authStore.checkHealth
  }
}
