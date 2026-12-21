import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { validActivityQuery, vietnamToday, type ActivityMode, type ActivityQuery, type DashboardActivity, type DashboardActivityRepository } from '../domain/dashboard-activity'

export function createDashboardActivityState(repository: DashboardActivityRepository, session: Readonly<Ref<string | null>>, now = new Date()) {
  const today = vietnamToday(now), periods = { DAY: today, MONTH: today.slice(0, 7), YEAR: today.slice(0, 4) }
  const selection = shallowRef<ActivityQuery>({ mode: 'DAY', period: periods.DAY })
  const data = shallowRef<DashboardActivity | null>(null), loading = ref(false), error = ref<string | null>(null)
  let epoch = 0, pending: Promise<void> | null = null
  function clear() { epoch++; pending = null; data.value = null; error.value = null; loading.value = false }
  function load(): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    if (pending) return pending
    if (!validActivityQuery(selection.value)) { clear(); error.value = 'Chọn thời gian hợp lệ trong khoảng 1971–9998.'; return Promise.resolve() }
    const version = epoch, key = session.value, query = { ...selection.value }
    loading.value = true; error.value = null; data.value = null
    const request = (async () => {
      try {
        const result = await repository.activity(query)
        if (version === epoch && key === session.value) data.value = result
      } catch (failure) {
        if (version === epoch && key === session.value) error.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR'
          ? failure.message : 'Chưa tải được biểu đồ. Vui lòng thử lại.'
      } finally {
        if (version === epoch && key === session.value) { loading.value = false; pending = null }
      }
    })()
    pending = request; return request
  }
  const stop = watch(session, () => { clear(); if (session.value) void load() }, { flush: 'sync' })
  function selectMode(mode: ActivityMode) {
    if (mode === selection.value.mode) return
    clear(); selection.value = { mode, period: periods[mode] }; void load()
  }
  function setPeriod(period: string) {
    if (period === selection.value.period) return
    periods[selection.value.mode] = period
    clear(); selection.value = { mode: selection.value.mode, period }; void load()
  }
  return { selection, data, loading, error, load, selectMode, setPeriod, clear, dispose: stop }
}
