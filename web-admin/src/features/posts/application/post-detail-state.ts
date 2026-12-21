import { ref, shallowRef, watch, type Ref } from 'vue'
import { AppError } from '@/core/errors/app-error'
import type { PostRecord } from '../domain/post'
export function createPostDetailState(repository: { detail(id: number): Promise<PostRecord> }, session: Readonly<Ref<string | null>>) {
  const id = ref<number | null>(null), post = shallowRef<PostRecord | null>(null), loading = ref(false), error = ref<string | null>(null), needsLogin = ref(false)
  let epoch = 0
  function close() { epoch++; id.value = null; post.value = null; loading.value = false; error.value = null; needsLogin.value = false }
  const stop = watch(session, close, { flush: 'sync' })
  async function open(value: number) {
    if (!session.value) { close(); return }
    const generation = ++epoch, key = session.value
    id.value = value; post.value = null; loading.value = true; error.value = null; needsLogin.value = false
    try {
      const result = await repository.detail(value)
      if (generation === epoch && key === session.value) post.value = result
    } catch (failure) {
      if (generation !== epoch || key !== session.value) return
      needsLogin.value = failure instanceof AppError && ['FORBIDDEN', 'UNAUTHORIZED'].includes(failure.code)
      error.value = failure instanceof AppError && failure.code !== 'NETWORK_ERROR' ? failure.message : 'Không thể tải bài viết. Kiểm tra kết nối và thử lại.'
    } finally { if (generation === epoch && key === session.value) loading.value = false }
  }
  return { id, post, loading, error, needsLogin, open, close, dispose: stop }
}
