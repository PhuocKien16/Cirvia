import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import type { ModerationLabRepository, TestLabResponse } from '../domain/moderation'
import { moderationRequestId } from './moderation-request-id'

export function createModerationLabState(repository: ModerationLabRepository, session: Readonly<Ref<string | null>>, onDenied?: (failure: AppError) => void) {
  const text = ref(''), synthetic = ref(false), loading = ref(false), response = shallowRef<TestLabResponse | null>(null), error = ref<string | null>(null), needsLogin = ref(false)
  let epoch = 0, requestId: string | null = null
  const invalidate = () => { epoch++; requestId = null; response.value = null; error.value = null; loading.value = false }
  const stopText = watch(text, invalidate, { flush: 'sync' })
  const clear = () => { invalidate(); text.value = ''; synthetic.value = false; needsLogin.value = false }
  const stopSession = watch(session, clear, { flush: 'sync' })
  async function analyze() {
    if (!session.value || loading.value) return
    if (!synthetic.value || !text.value.trim() || text.value.length > 3000) { error.value = 'Xác nhận văn bản tổng hợp và nhập tối đa 3000 đơn vị UTF-16.'; return }
    const generation = ++epoch, key = session.value
    loading.value = true; response.value = null; error.value = null; needsLogin.value = false
    try {
      requestId ??= moderationRequestId()
      const result = await repository.testLab({ clientRequestId: requestId, text: text.value, synthetic: true })
      if (generation === epoch && key === session.value) response.value = result
    } catch (failure) {
      if (generation !== epoch || key !== session.value) return
      if (failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)) { clear(); needsLogin.value = true; onDenied?.(failure) }
      error.value = failure instanceof AppError ? failure.message : 'Không kết nối được Test Lab. Thử lại sẽ dùng cùng mã yêu cầu.'
    } finally { if (generation === epoch && key === session.value) loading.value = false }
  }
  return { text, synthetic, loading, response, error, needsLogin, analyze, clear, dispose: () => { clear(); stopText(); stopSession() } }
}
