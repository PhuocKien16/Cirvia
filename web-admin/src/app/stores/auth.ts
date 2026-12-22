import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import type { User } from '@/features/auth/domain/models/user'
import type { AuthRepository } from '@/features/auth/domain/repositories/auth-repository'
import { AuthApiRepository } from '@/features/auth/data/auth-api-repository'
import { AuthMockRepository } from '@/features/auth/data/auth-mock-repository'
import { env } from '@/core/config/env'
import { AppError } from '@/core/errors/app-error'
import {
  registerSessionExpiredHandler,
  TOKEN_KEY,
  sessionGeneration,
  runAdminStoreCleanups
} from '@/core/http/session-events'

const authRepository: AuthRepository =
  env.dataMode === 'api' ? new AuthApiRepository() : new AuthMockRepository()

export const useAuthStore = defineStore('auth', () => {
  localStorage.removeItem(TOKEN_KEY)
  const token = ref(sessionStorage.getItem(TOKEN_KEY))
  const user = ref<User | null>(null)
  const isInitialized = ref(false)
  const loading = ref(false)
  const errorMessage = ref<string | null>(null)
  const sessionNotice = ref<string | null>(null)

  let invalidating = false
  let activeVerifyPromise: Promise<boolean> | null = null

  const isAuthenticated = computed(() => !!token.value && !!user.value)
  const isAdmin = computed(() => user.value?.role === 'ADMIN')

  function clearLocalSession(notice?: string | null) {
    activeVerifyPromise = null
    loading.value = false
    errorMessage.value = null
    token.value = null
    user.value = null
    sessionStorage.removeItem(TOKEN_KEY)
    localStorage.removeItem(TOKEN_KEY)
    isInitialized.value = true
    if (notice !== undefined) {
      sessionNotice.value = notice
    }
    runAdminStoreCleanups()
  }

  function invalidateExpiredSession(reason?: string) {
    if (invalidating || !token.value) return
    invalidating = true
    try {
      clearLocalSession(
        reason || 'Phiên quản trị đã hết hạn hoặc bị thu hồi. Vui lòng đăng nhập lại.'
      )
    } finally {
      invalidating = false
    }
  }

  registerSessionExpiredHandler(invalidateExpiredSession)

  async function login(email: string, pass: string): Promise<boolean> {
    if (loading.value) return false
    const generation = sessionGeneration()
    loading.value = true
    errorMessage.value = null
    sessionNotice.value = null
    try {
      const session = await authRepository.login(email, pass)

      if (generation !== sessionGeneration()) return false
      if (session.user.role !== 'ADMIN') {
        throw new AppError('Tài khoản không có quyền quản trị viên (ADMIN)', 'FORBIDDEN', undefined, 403)
      }

      sessionStorage.setItem(TOKEN_KEY, session.token)
      runAdminStoreCleanups()
      loading.value = false
      token.value = session.token
      user.value = session.user
      localStorage.removeItem(TOKEN_KEY)
      isInitialized.value = true
      return true
    } catch (err: unknown) {
      if (generation !== sessionGeneration()) return false
      clearLocalSession(null)
      if (err instanceof AppError) {
        errorMessage.value = err.message
      } else if (err instanceof Error) {
        errorMessage.value = err.message
      } else {
        errorMessage.value = 'Đăng nhập thất bại. Vui lòng thử lại.'
      }
      return false
    }
  }

  async function verifySession(): Promise<boolean> {
    if (!token.value) {
      clearLocalSession(null)
      return false
    }
    if (activeVerifyPromise) {
      return activeVerifyPromise
    }

    loading.value = true
    const generation = sessionGeneration()
    activeVerifyPromise = (async () => {
      try {
        const serverUser = await authRepository.getCurrentUser()
        if (generation !== sessionGeneration()) return false
        if (serverUser.role !== 'ADMIN') {
          throw new AppError('Tài khoản không có quyền quản trị viên', 'FORBIDDEN', undefined, 403)
        }
        user.value = serverUser
        isInitialized.value = true
        return true
      } catch (err: unknown) {
        if (generation !== sessionGeneration()) return false
        if (err instanceof AppError && (err.code === 'NETWORK_ERROR' || (err.status ?? 0) >= 500)) {
          // Do not misclassify transient network loss as session expiration,
          // but still block unverified startup access until Backend is reachable.
          errorMessage.value = err.message
          isInitialized.value = false
          return false
        }
        clearLocalSession(err instanceof AppError && err.status === 403
          ? 'Tài khoản không có quyền quản trị viên.'
          : 'Phiên quản trị đã hết hạn hoặc không hợp lệ. Vui lòng đăng nhập lại.')
        return false
      } finally {
        if (generation === sessionGeneration()) {
          loading.value = false
          activeVerifyPromise = null
        }
      }
    })()

    return activeVerifyPromise
  }

  async function logout() {
    const previous = token.value
    clearLocalSession(null)
    if (!previous) return
    try {
      await authRepository.logout(previous)
    } catch {
      // Local access has already been removed even if revocation is unreachable.
    }
  }

  async function checkHealth() {
    return await authRepository.checkHealth()
  }

  return {
    token,
    user,
    isInitialized,
    loading,
    errorMessage,
    sessionNotice,
    isAuthenticated,
    isAdmin,
    login,
    verifySession,
    logout,
    invalidateExpiredSession,
    checkHealth
  }
})
