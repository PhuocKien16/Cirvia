import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import type { User } from '@/features/auth/domain/models/user'
import type { AuthRepository } from '@/features/auth/domain/repositories/auth-repository'
import { AuthApiRepository } from '@/features/auth/data/auth-api-repository'
import { AuthMockRepository } from '@/features/auth/data/auth-mock-repository'
import { env } from '@/core/config/env'
import { AppError } from '@/core/errors/app-error'

const authRepository: AuthRepository =
  env.dataMode === 'api' ? new AuthApiRepository() : new AuthMockRepository()

const TOKEN_KEY = 'cirvia_admin_token'

export const useAuthStore = defineStore('auth', () => {
  const token = ref<string | null>(sessionStorage.getItem(TOKEN_KEY) || localStorage.getItem(TOKEN_KEY))
  const user = ref<User | null>(null)
  const isInitialized = ref(false)
  const loading = ref(false)
  const errorMessage = ref<string | null>(null)

  const isAuthenticated = computed(() => !!token.value && !!user.value)
  const isAdmin = computed(() => user.value?.role === 'ADMIN')

  async function login(email: string, pass: string): Promise<boolean> {
    loading.value = true
    errorMessage.value = null
    try {
      const session = await authRepository.login(email, pass)

      // Strict role check: Web Admin strictly requires ADMIN role
      if (session.user.role !== 'ADMIN') {
        throw new AppError('Tài khoản không có quyền quản trị viên (ADMIN)', 'FORBIDDEN')
      }

      token.value = session.token
      user.value = session.user
      sessionStorage.setItem(TOKEN_KEY, session.token)
      localStorage.removeItem(TOKEN_KEY) // prefer sessionStorage per D01
      isInitialized.value = true
      return true
    } catch (err: unknown) {
      logout()
      if (err instanceof AppError) {
        errorMessage.value = err.message
      } else if (err instanceof Error) {
        errorMessage.value = err.message
      } else {
        errorMessage.value = 'Đăng nhập thất bại. Vui lòng thử lại.'
      }
      return false
    } finally {
      loading.value = false
    }
  }

  async function verifySession(): Promise<boolean> {
    if (!token.value) {
      logout()
      isInitialized.value = true
      return false
    }

    loading.value = true
    try {
      const serverUser = await authRepository.getCurrentUser()
      if (serverUser.role !== 'ADMIN') {
        throw new AppError('Tài khoản không có quyền quản trị viên', 'FORBIDDEN')
      }
      user.value = serverUser
      isInitialized.value = true
      return true
    } catch {
      // Token expired, revoked on backend, or insufficient permissions
      logout()
      isInitialized.value = true
      return false
    } finally {
      loading.value = false
    }
  }

  async function logout() {
    try {
      if (token.value) {
        await authRepository.logout()
      }
    } catch {
      // ignore network errors on logout
    } finally {
      token.value = null
      user.value = null
      sessionStorage.removeItem(TOKEN_KEY)
      localStorage.removeItem(TOKEN_KEY)
      isInitialized.value = true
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
    isAuthenticated,
    isAdmin,
    login,
    verifySession,
    logout,
    checkHealth
  }
})
