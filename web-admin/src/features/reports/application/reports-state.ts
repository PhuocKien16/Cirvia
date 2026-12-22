import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import type { ReportRecord, ReportsQuery, ReportsRepository, ReportsStatistics } from '../domain/report'
export function createReportsState(repository: ReportsRepository, session: Readonly<Ref<string | null>>) {
  const items = shallowRef<ReportRecord[]>([]), statistics = shallowRef<ReportsStatistics | null>(null)
  const query = shallowRef<ReportsQuery>({ page: 0, size: 10, state: null })
  const loaded = ref(false), loading = ref(false), statsLoading = ref(false), total = ref(0), needsLogin = ref(false)
  const error = ref<string | null>(null), statsError = ref<string | null>(null)
  let epoch = 0, sequence = 0, statsSequence = 0, pending: Promise<void> | null = null, statsPending: Promise<void> | null = null, signature = ''
  function clear() {
    epoch++; sequence++; statsSequence++; pending = statsPending = null; signature = ''
    query.value = { page: 0, size: 10, state: null }
    items.value = []; statistics.value = null; total.value = 0; loaded.value = loading.value = statsLoading.value = needsLogin.value = false
    error.value = statsError.value = null
  }
  const stop = watch(session, clear, { flush: 'sync' })
  const current = (generation: number, key: string | null) => generation === epoch && !!key && key === session.value
  const unauthorized = (failure: unknown) => failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
  function failureText(failure: unknown) { return failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Không thể tải báo cáo. Kiểm tra kết nối và thử lại.' }
  function deny(failure: unknown) { clear(); needsLogin.value = true; error.value = failureText(failure) }
  function load(value = query.value, force = false): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    const keySignature = JSON.stringify(value)
    if (signature === keySignature && pending && !force) return pending
    if (signature === keySignature && loaded.value && !force) return Promise.resolve()
    const generation = epoch, key = session.value, requestId = ++sequence
    signature = keySignature; query.value = { ...value }; items.value = []; total.value = 0; loaded.value = false; loading.value = true; error.value = null
    const request = (async () => {
      try {
        const page = await repository.list(value)
        if (!current(generation, key) || requestId !== sequence) return
        const last = Math.max(0, page.totalPages - 1)
        if (value.page > last) { pending = null; await load({ ...value, page: last }, true); return }
        items.value = page.content; total.value = page.totalElements; loaded.value = true; needsLogin.value = false
      } catch (failure) {
        if (!current(generation, key) || requestId !== sequence) return
        if (unauthorized(failure)) deny(failure)
        else error.value = failureText(failure)
      } finally { if (current(generation, key) && requestId === sequence) { loading.value = false; pending = null } }
    })()
    pending = request; return request
  }
  function loadStatistics(force = false): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    if (statsPending && !force) return statsPending
    if (statistics.value && !force) return Promise.resolve()
    const generation = epoch, key = session.value, requestId = ++statsSequence
    statsLoading.value = true; statsError.value = null
    const request = (async () => {
      try {
        const counts = await repository.statistics()
        if (current(generation, key) && requestId === statsSequence) statistics.value = counts
      } catch (failure) {
        if (!current(generation, key) || requestId !== statsSequence) return
        if (unauthorized(failure)) deny(failure)
        else { statistics.value = null; statsError.value = failureText(failure) }
      } finally { if (current(generation, key) && requestId === statsSequence) { statsLoading.value = false; statsPending = null } }
    })()
    statsPending = request; return request
  }
  return { items, statistics, query, total, loaded, loading, statsLoading, needsLogin, error, statsError, load, loadStatistics, clear, dispose: stop }
}
