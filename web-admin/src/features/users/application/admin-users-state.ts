import { computed, ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { userStatistics, type AdminUser, type AdminUsersRepository } from '../domain/admin-user'
import type { UserStatus } from '@/features/auth/domain/models/user'

export function createAdminUsersState(repository: AdminUsersRepository, sessionKey: Readonly<Ref<string | null>>) {
  const users = shallowRef<AdminUser[]>([])
  const loading = ref(false), loaded = ref(false), canChangeStatus = ref(false), mutating = ref(false)
  const error = ref<string | null>(null), mutationError = ref<string | null>(null)
  const needsLogin = ref(false), loadedAt = ref<Date | null>(null)
  let generation = 0
  let inFlight: Promise<void> | null = null

  function clear() {
    generation++
    inFlight = null
    users.value = []
    loaded.value = false
    loading.value = false
    mutating.value = false
    canChangeStatus.value = false
    error.value = mutationError.value = null
    needsLogin.value = false
    loadedAt.value = null
  }
  const stop = watch(sessionKey, clear, { flush: 'sync' })
  function current(epoch: number, key: string | null) {
    return epoch === generation && key !== null && key === sessionKey.value
  }

  function load(force = false): Promise<void> {
    if (!sessionKey.value) { clear(); return Promise.resolve() }
    if (inFlight) return inFlight
    if (mutating.value) return Promise.resolve()
    if (loaded.value && !force) return Promise.resolve()
    const epoch = generation, key = sessionKey.value
    loading.value = true
    error.value = null
    const request = (async () => {
      try {
        const [rows, capability] = await Promise.all([
          repository.list(), repository.supportsStatusChange().catch(() => false)
        ])
        if (!current(epoch, key)) return
        users.value = rows
        canChangeStatus.value = capability
        loaded.value = true
        needsLogin.value = false
        loadedAt.value = new Date()
      } catch (failure) {
        if (!current(epoch, key)) return
        users.value = []
        loaded.value = false
        canChangeStatus.value = false
        loadedAt.value = null
        needsLogin.value = failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
        error.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR'
          ? failure.message : 'Không thể tải dữ liệu. Kiểm tra kết nối và thử lại.'
      } finally {
        if (current(epoch, key)) { loading.value = false; inFlight = null }
      }
    })()
    inFlight = request
    return request
  }

  async function changeStatus(id: number, status: UserStatus): Promise<boolean> {
    if (loading.value || !loaded.value || mutating.value || !sessionKey.value || !canChangeStatus.value) return false
    const target = users.value.find(user => user.id === id)
    if (!target || target.role !== 'USER' || target.status === status) return false
    const epoch = generation, key = sessionKey.value
    mutating.value = true
    mutationError.value = null
    try {
      const updated = await repository.updateStatus(id, status)
      if (!current(epoch, key)) return false
      users.value = users.value.map(user => user.id === id ? updated : user)
      return true
    } catch (failure) {
      if (!current(epoch, key)) return false
      if (failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)) {
        clear()
        needsLogin.value = true
        error.value = failure.message
        return false
      }
      mutationError.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR'
        ? failure.message : 'Chưa xác nhận được thay đổi. Hãy làm mới để đối chiếu trước khi thử lại.'
      return false
    } finally {
      if (current(epoch, key)) mutating.value = false
    }
  }

  return { users, loading, loaded, error, needsLogin, loadedAt, canChangeStatus, mutating, mutationError,
    statistics: computed(() => loaded.value ? userStatistics(users.value) : null),
    load, clear, changeStatus, dispose: stop }
}
