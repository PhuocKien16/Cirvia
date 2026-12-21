import { computed } from 'vue'
import { useAuthStore } from '@/app/stores/auth'
export function adminContentSession() {
  const auth = useAuthStore()
  return computed(() => auth.isAdmin && auth.isAuthenticated ? `${auth.user!.id}:${auth.token}` : null)
}
