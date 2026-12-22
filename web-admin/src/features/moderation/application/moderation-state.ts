import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { initialJobQuery, initialModerationQuery, type JobPage, type JobQuery, type AnalysisDetail, type AnalysisPage, type ModerationQuery, type ModerationRepository, type ModerationStatistics, type ModerationStatus } from '../domain/moderation'

export function createModerationState(repository: ModerationRepository, session: Readonly<Ref<string | null>>) {
  const params = ref(initialModerationQuery()), status = shallowRef<ModerationStatus | null>(null)
  const page = shallowRef<AnalysisPage | null>(null), statistics = shallowRef<ModerationStatistics | null>(null)
  const loading = ref(false), error = ref<string | null>(null), errorCode = ref<string | null>(null), needsLogin = ref(false)
  const detailId = ref<number | null>(null), detail = shallowRef<AnalysisDetail | null>(null), detailLoading = ref(false), detailError = ref<string | null>(null)
  const queueParams = ref(initialJobQuery()), queue = shallowRef<JobPage | null>(null), queueLoading = ref(false), queueError = ref<string | null>(null)
  let epoch = 0, detailEpoch = 0, queueEpoch = 0
  function close() { detailEpoch++; detailId.value = null; detail.value = null; detailLoading.value = false; detailError.value = null }
  function clear() { epoch++; queueEpoch++; close(); queue.value = null; queueLoading.value = false; queueError.value = null; page.value = null; statistics.value = null; status.value = null; loading.value = false; error.value = null; errorCode.value = null; needsLogin.value = false }
  function deny(failure: AppError) { clear(); needsLogin.value = true; error.value = failure.message; errorCode.value = failure.code }
  const stop = watch(session, () => {
    clear()
    params.value = initialModerationQuery()
    queueParams.value = initialJobQuery()
  }, { flush: 'sync' })
  function failureMessage(failure: unknown) {
    return failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Không thể kết nối API lịch sử AI. Kiểm tra kết nối và thử lại.'
  }
  async function load(next: ModerationQuery = params.value) {
    if (!session.value) { clear(); return }
    const generation = ++epoch, key = session.value
    params.value = { ...next }; page.value = null; statistics.value = null; status.value = null; loading.value = true; error.value = null; errorCode.value = null; needsLogin.value = false
    const current = () => generation === epoch && key === session.value
    try {
      const ready = await repository.status()
      if (!current()) return
      status.value = ready
      if (ready.storageState !== 'READY') throw new AppError(ready.storageState === 'SCHEMA_MISSING' ? 'Database chưa có schema lịch sử AI đã được duyệt.' : 'Chưa kết nối được kho lịch sử AI.', ready.storageState)
      const [rows, counts] = await Promise.all([repository.list({ ...next }), repository.statistics({ ...next })])
      if (!current()) return
      page.value = rows; statistics.value = counts
      await loadQueue()
    } catch (failure) {
      if (!current()) return
      errorCode.value = failure instanceof AppError ? failure.code : 'NETWORK_ERROR'
      needsLogin.value = ['FORBIDDEN', 'UNAUTHORIZED'].includes(errorCode.value)
      if (needsLogin.value) { status.value = null; close() }
      error.value = failureMessage(failure)
    } finally { if (current()) loading.value = false }
  }
  async function loadQueue(next: JobQuery = queueParams.value) {
    if (!session.value || !repository.queue) return
    const generation = ++queueEpoch, key = session.value
    queueParams.value = { ...next }; queue.value = null; queueLoading.value = true; queueError.value = null
    try {
      const rows = await repository.queue({ ...next })
      if (generation === queueEpoch && key === session.value) queue.value = rows
    } catch (failure) {
      if (generation !== queueEpoch || key !== session.value) return
      if (failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)) { clear(); needsLogin.value = true; error.value = failure.message; errorCode.value = failure.code; return }
      queueError.value = failureMessage(failure)
    } finally { if (generation === queueEpoch && key === session.value) queueLoading.value = false }
  }
  async function open(id: number) {
    if (!session.value) { clear(); return }
    const generation = ++detailEpoch, key = session.value
    detailId.value = id; detail.value = null; detailLoading.value = true; detailError.value = null
    try {
      const result = await repository.detail(id)
      if (generation === detailEpoch && key === session.value) detail.value = result
    } catch (failure) {
      if (generation !== detailEpoch || key !== session.value) return
      if (failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)) {
        clear(); needsLogin.value = true; errorCode.value = failure.code; error.value = failure.message; return
      }
      detailError.value = failureMessage(failure)
    } finally { if (generation === detailEpoch && key === session.value) detailLoading.value = false }
  }
  return { params, status, page, statistics, loading, error, errorCode, needsLogin, queue, queueParams, queueLoading, queueError, loadQueue, detailId, detail, detailLoading, detailError, load, open, close, clear, deny, dispose: () => { clear(); stop() } }
}
