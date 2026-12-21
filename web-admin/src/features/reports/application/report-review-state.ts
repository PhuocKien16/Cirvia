import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { reportTransitions, type ReportDetail, type ReportReviewRepository, type ReportState } from '../domain/report'
export function createReportReviewState(repository: ReportReviewRepository, session: Readonly<Ref<string | null>>, effects: {
  refresh(): Promise<void>; deny(message: string): void; busy?(): boolean
}) {
  const id = ref<number | null>(null), detail = shallowRef<ReportDetail | null>(null)
  const loading = ref(false), mutating = ref(false), canReview = ref(false), capabilityChecked = ref(false), needsLogin = ref(false), conflicted = ref(false), needsRefresh = ref(false)
  const error = ref<string | null>(null), mutationError = ref<string | null>(null)
  let epoch = 0, pending: Promise<void> | null = null
  function clear() {
    epoch++; pending = null; id.value = null; detail.value = null
    loading.value = mutating.value = canReview.value = capabilityChecked.value = needsLogin.value = conflicted.value = needsRefresh.value = false
    error.value = mutationError.value = null
  }
  function close() { if (!mutating.value) clear() }
  const stop = watch(session, clear, { flush: 'sync' })
  const current = (generation: number, key: string | null) => generation === epoch && !!key && key === session.value
  const denied = (failure: unknown) => failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
  function deny(failure: AppError) { clear(); needsLogin.value = true; error.value = failure.message; effects.deny(failure.message) }
  function open(value: number): Promise<void> {
    if (!session.value) { clear(); return Promise.resolve() }
    if (mutating.value) return Promise.resolve()
    if (id.value === value && pending) return pending
    const generation = ++epoch, key = session.value
    id.value = value; detail.value = null; loading.value = true; error.value = mutationError.value = null
    needsLogin.value = conflicted.value = needsRefresh.value = canReview.value = capabilityChecked.value = false
    const request = (async () => {
      try {
        const [record, capability] = await Promise.all([repository.detail(value), repository.supportsReview().catch(() => false)])
        if (!current(generation, key)) return
        detail.value = record; canReview.value = capability; capabilityChecked.value = true
      } catch (failure) {
        if (!current(generation, key)) return
        if (denied(failure)) deny(failure as AppError)
        else error.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Không thể tải chi tiết báo cáo. Kiểm tra kết nối và thử lại.'
      } finally { if (current(generation, key)) { loading.value = false; pending = null } }
    })()
    pending = request; return request
  }
  async function review(state: ReportState, note: string) {
    const record = detail.value
    if (!record || !session.value || loading.value || mutating.value || needsRefresh.value || !canReview.value || effects.busy?.() || !reportTransitions(record.report.state).includes(state)) return false
    if (note.length > 1000) { mutationError.value = 'Ghi chú tối đa 1000 ký tự.'; return false }
    const generation = epoch, key = session.value
    mutating.value = true; mutationError.value = null; conflicted.value = false
    try {
      const updated = await repository.review(record.report.id, { expectedState: record.report.state, state, resolutionNote: note })
      if (!current(generation, key)) return false
      detail.value = updated
      await effects.refresh()
      return current(generation, key)
    } catch (failure) {
      if (!current(generation, key)) return false
      if (denied(failure)) { deny(failure as AppError); return false }
      mutationError.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Chưa xác nhận được kết quả xét duyệt. Hãy làm mới để đối chiếu trước khi thử lại.'
      needsRefresh.value = true
      if (failure instanceof AppError && failure.code === 'REPORT_CONFLICT') {
        conflicted.value = true
        try {
          const latest = await repository.detail(record.report.id)
          if (!current(generation, key)) return false
          detail.value = latest; needsRefresh.value = false
          await effects.refresh()
        } catch (refreshFailure) {
          if (!current(generation, key)) return false
          if (denied(refreshFailure)) deny(refreshFailure as AppError)
        }
      }
      return false
    } finally { if (current(generation, key)) mutating.value = false }
  }
  return { id, detail, loading, mutating, canReview, capabilityChecked, needsLogin, conflicted, needsRefresh, error, mutationError, open, review, close, clear, dispose: stop }
}
