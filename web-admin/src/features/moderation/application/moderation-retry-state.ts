import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import { moderationRequestId } from './moderation-request-id'
import type { AuditPage, ModerationJob, ModerationRetryRepository, RetryReason, RetryReceipt } from '../domain/moderation'

export function createModerationRetryState(repository: ModerationRetryRepository, session: Readonly<Ref<string | null>>, onDenied?: (failure: AppError) => void) {
  const job = shallowRef<ModerationJob | null>(null), reason = ref<RetryReason>('REVIEW_AGAIN'), confirmed = ref(false)
  const sending = ref(false), auditLoading = ref(false), audit = shallowRef<AuditPage | null>(null), receipt = shallowRef<RetryReceipt | null>(null), error = ref<string | null>(null)
  let epoch = 0, auditEpoch = 0, requestId: string | null = null
  function close() { epoch++; auditEpoch++; job.value = null; audit.value = null; receipt.value = null; sending.value = false; auditLoading.value = false; confirmed.value = false; requestId = null; error.value = null }
  const stop = watch(session, close, { flush: 'sync' })
  const stopReason = watch(reason, () => { requestId = null; confirmed.value = false }, { flush: 'sync' })
  function message(failure: unknown) { return failure instanceof AppError ? failure.message : 'Không kết nối được API. Thử lại giữ nguyên mã yêu cầu để tránh gửi trùng.' }
  async function loadAudit(page = 0) {
    if (!session.value || !job.value) return
    const generation = epoch, auditGeneration = ++auditEpoch, key = session.value, id = job.value.id
    auditLoading.value = true; error.value = null
    try { const rows = await repository.audit(id, page, 5); if (generation === epoch && auditGeneration === auditEpoch && key === session.value) audit.value = rows }
    catch (failure) { if (generation === epoch && auditGeneration === auditEpoch && key === session.value) { if (failure instanceof AppError && ['UNAUTHORIZED', 'FORBIDDEN'].includes(failure.code)) { close(); onDenied?.(failure) }; error.value = message(failure) } }
    finally { if (generation === epoch && auditGeneration === auditEpoch && key === session.value) auditLoading.value = false }
  }
  async function open(row: ModerationJob) { close(); if (!session.value) return; job.value = { ...row }; reason.value = row.jobStatus === 'FAILED' ? 'RETRY_FAILURE' : 'REVIEW_AGAIN'; await loadAudit() }
  async function submit() {
    if (!session.value || !job.value || sending.value || !confirmed.value || receipt.value) return
    const generation = epoch, key = session.value, selected = job.value
    sending.value = true; error.value = null
    try {
      requestId ??= moderationRequestId()
      const result = await repository.retry(selected.id, { clientRequestId: requestId, expectedAttemptCount: selected.attemptCount, reasonCode: reason.value })
      if (generation !== epoch || key !== session.value) return
      receipt.value = result; confirmed.value = false; await loadAudit()
    } catch (failure) { if (generation === epoch && key === session.value) { if (failure instanceof AppError && ['UNAUTHORIZED', 'FORBIDDEN'].includes(failure.code)) { close(); onDenied?.(failure) }; error.value = message(failure) } }
    finally { if (generation === epoch && key === session.value) sending.value = false }
  }
  return { job, reason, confirmed, sending, auditLoading, audit, receipt, error, open, close, submit, loadAudit, dispose: () => { close(); stop(); stopReason() } }
}
